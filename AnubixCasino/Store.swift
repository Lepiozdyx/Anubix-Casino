import SwiftUI
import Observation

// MARK: - Data model

struct MemRound: Codable { var day: String; var acc: Double }
struct BreathRec: Codable { var day: String; var sec: Int; var mood: Int? }
struct JournalEntry: Codable, Identifiable {
    var id = UUID()
    var date: Date
    var wanted: Bool
    var resisted: Bool
    var helped: [String]
    var mood: Int
    var note: String
    var sample = false
}
struct Hotline: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var phone: String
    var note = ""
}
struct Settings: Codable {
    var sound = true
    var haptics = true
    var reduceMotion = false
    var breakReminder = true
    var dailyLimit = 0 // minutes, 0 = no limit
}

struct AppState: Codable {
    var onboarded = false
    var tutorialDone = false
    var wisdom = 0
    var streak = 0
    var lastDay = ""
    var memLevel = 1
    var memBest = 1
    var memRounds = 0
    var memPerfect = 0
    var memHist: [MemRound] = []
    var pairsBest = 0
    var pairsGames = 0
    var seqBest = 0
    var breathSec = 0
    var breathHist: [BreathRec] = []
    var impulses = 0
    var journal: [JournalEntry] = []
    var reason = ""
    var closeName = ""
    var closePhone = ""
    var customLines: [Hotline] = []
    var settings = Settings()
    var usage: [String: Int] = [:]
    var limitShownDay = ""
    var unlocked: [String] = []
    var demo = false
}

enum Day {
    static func key(_ offset: Int = 0) -> String {
        let d = Calendar.current.date(byAdding: .day, value: offset, to: Date()) ?? Date()
        let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

// MARK: - Screens

enum Screen: Hashable {
    case splash, onboarding, about, home, progress, journal, settings, memory, pairs, sequence, breath, calm, sos
    var isTab: Bool { [.home, .progress, .journal, .settings].contains(self) }
}

enum TourTarget: Hashable { case wisdom, memoryCard, breathCard, progressTab, sos }

struct ModalData: Identifiable {
    let id = UUID()
    var title: String
    var text: String
    var buttons: [(String, () -> Void)]
}

struct Achievement: Identifiable {
    let id: String
    let symbol: EgyptSymbol
    let title: String
    let detail: String
    let check: (AppState) -> Bool
}

// MARK: - Store

@Observable
final class Store {
    var s: AppState { didSet { save() } }
    var shownWisdom: Int

    // Navigation
    var screen: Screen = .splash
    var doorsClosed = false
    var doorLight = false
    var sosBack: Screen = .home
    private var navigating = false

    // Overlays
    var tourStep: Int?
    var modal: ModalData?
    var toast: String?

    let fx = FX()

    private static let key = "anubix.state.v1"
    @ObservationIgnored private let saveQueue = DispatchQueue(label: "Anubix.state", qos: .utility)
    @ObservationIgnored private var usage: [String: Int] = [:]
    private(set) var todayMinutes = 0

    init() {
        let initial: AppState
        if let data = UserDefaults.standard.data(forKey: Store.key),
           let saved = try? JSONDecoder().decode(AppState.self, from: data) {
            initial = saved
        } else {
            var demo = AppState()
            Store.seedDemo(&demo)
            initial = demo
        }
        s = initial
        shownWisdom = initial.wisdom
        usage = initial.usage
        todayMinutes = initial.usage[Day.key(), default: 0] / 60
        touchDay()
        applySettings()
    }

    private func save() {
        var snapshot = s
        snapshot.usage = usage
        saveQueue.async { [snapshot] in
            if let data = try? JSONEncoder().encode(snapshot) {
                UserDefaults.standard.set(data, forKey: Store.key)
            }
        }
    }

    func flushSaves() {
        saveQueue.sync {}
    }

    func applySettings() {
        Haptic.enabled = s.settings.haptics
        Sound.shared.setEnabled(s.settings.sound)
    }

    /// Sample data so the progress screens aren't empty on first launch.
    static func seedDemo(_ st: inout AppState) {
        st.demo = true
        st.wisdom = 126
        st.memLevel = 3; st.memBest = 3; st.memRounds = 9; st.memPerfect = 2
        let accs = [0.6, 0.67, 0.73, 0.8, 0.75, 0.87]
        for (i, a) in accs.enumerated() { st.memHist.append(MemRound(day: Day.key(i - 6), acc: a)) }
        st.memHist.append(MemRound(day: Day.key(-2), acc: 0.8))
        st.impulses = 2
        st.breathSec = 240
        st.breathHist = [BreathRec(day: Day.key(-3), sec: 180, mood: 3), BreathRec(day: Day.key(-1), sec: 60, mood: 2)]
        st.pairsBest = 14; st.pairsGames = 2; st.seqBest = 6
        st.journal = [
            JournalEntry(date: Date().addingTimeInterval(-86400 * 1.2), wanted: true, resisted: true,
                         helped: ["Ra's Breath", "A walk"], mood: 3,
                         note: "Felt the urge after work. Three minutes of breathing and it passed.", sample: true),
            JournalEntry(date: Date().addingTimeInterval(-86400 * 3.4), wanted: false, resisted: false,
                         helped: ["Memory game"], mood: 4, note: "A calm day.", sample: true)
        ]
    }

    func resetAll() {
        let keepOnboard = s.onboarded
        var st = AppState()
        st.onboarded = keepOnboard
        st.tutorialDone = true
        st.settings = s.settings
        st.lastDay = Day.key(); st.streak = 1
        usage.removeAll()
        todayMinutes = 0
        s = st
        shownWisdom = 0
    }

    private func touchDay() {
        let t = Day.key()
        guard s.lastDay != t else { return }
        s.streak = s.lastDay == Day.key(-1) ? s.streak + 1 : 1
        s.lastDay = t
    }

    // MARK: Navigation with "tomb doors"

    func selectTab(_ tab: Screen) {
        guard !navigating, screen.isTab, tab.isTab, tab != screen else { return }
        screen = tab
    }

    func go(_ to: Screen, doors: Bool = true) {
        guard !navigating, to != screen else { return }
        if to == .sos { sosBack = screen.isTab || screen == .home ? screen : (screen == .sos ? .home : screen) }
        if !doors || s.settings.reduceMotion {
            withAnimation(.easeOut(duration: 0.25)) { screen = to }
            return
        }
        navigating = true
        Sound.shared.play(.door)
        withAnimation(.easeIn(duration: 0.34)) { doorsClosed = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.36) {
            Haptic.thud()
            self.screen = to
            withAnimation(.easeOut(duration: 0.18)) { self.doorLight = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                self.navigating = false
                withAnimation(.easeOut(duration: 0.55)) { self.doorsClosed = false; self.doorLight = false }
            }
        }
    }

    // MARK: Wisdom, ranks, achievements

    var rank: (name: String, index: Int, progress: Double, next: Int?) { Store.rank(for: s.wisdom) }

    static func rank(for w: Int) -> (name: String, index: Int, progress: Double, next: Int?) {
        let r = L.ranks
        var i = 0
        for (k, v) in r.enumerated() where w >= v.1 { i = k }
        if i == r.count - 1 { return (r[i].0, i, 1, nil) }
        let lo = r[i].1, hi = r[i + 1].1
        return (r[i].0, i, Double(w - lo) / Double(hi - lo), hi)
    }

    func addWisdom(_ n: Int, from: CGPoint?) {
        guard n > 0 else { return }
        let before = Store.rank(for: s.wisdom).index
        s.wisdom += n
        if let from, !s.settings.reduceMotion { fx.coins(from: from, count: min(6, max(2, n / 3))) }
        DispatchQueue.main.asyncAfter(deadline: .now() + (s.settings.reduceMotion ? 0 : 0.75)) {
            withAnimation(.snappy) { self.shownWisdom = self.s.wisdom }
        }
        let after = Store.rank(for: s.wisdom)
        if after.index > before {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.show(toast: "New rank: \(after.name)") }
        }
        checkAchievements()
    }

    static let achievements: [Achievement] = [
        Achievement(id: "first", symbol: .ankh, title: "First Scroll", detail: "Play a memory round") { $0.memRounds >= 1 },
        Achievement(id: "clean", symbol: .eye, title: "Clean Line", detail: "A memory round with no mistakes") { $0.memPerfect >= 1 },
        Achievement(id: "lvl5", symbol: .anubis, title: "Keeper of Memory", detail: "Level 5 in Pharaoh's Memory") { $0.memBest >= 5 },
        Achievement(id: "pairs", symbol: .scarab, title: "Master of Pairs", detail: "Pairs in 12 moves or fewer") { $0.pairsBest > 0 && $0.pairsBest <= 12 },
        Achievement(id: "seq", symbol: .ra, title: "Voice of Ra", detail: "A chain of 8 symbols") { $0.seqBest >= 8 },
        Achievement(id: "breath", symbol: .lotus, title: "Breath of Eternity", detail: "10 minutes of breathing") { $0.breathSec >= 600 },
        Achievement(id: "maat", symbol: .falcon, title: "Shield of Maat", detail: "5 urges resisted") { $0.impulses >= 5 },
        Achievement(id: "week", symbol: .pyramid, title: "Flame of the Week", detail: "7 days in a row") { $0.streak >= 7 }
    ]

    func checkAchievements() {
        for a in Store.achievements where a.check(s) && !s.unlocked.contains(a.id) {
            s.unlocked.append(a.id)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                Haptic.success(); Sound.shared.play(.bell)
                self.show(toast: "Amulet earned: \(a.title)")
            }
        }
    }

    func countImpulse() {
        s.impulses += 1
        show(toast: "Urge resisted. Total: \(s.impulses)")
        checkAchievements()
    }

    // MARK: Overlays

    func show(toast t: String) {
        withAnimation(.spring(duration: 0.4)) { toast = t }
        let mine = t
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
            if self.toast == mine { withAnimation(.easeIn(duration: 0.3)) { self.toast = nil } }
        }
    }

    func present(_ title: String, _ text: String, _ buttons: [(String, () -> Void)]) {
        withAnimation(.spring(duration: 0.35)) { modal = ModalData(title: title, text: text, buttons: buttons) }
    }

    // MARK: Time tracking (breaks and daily limit)

    private var continuous = 0

    func tick(active: Bool) {
        guard active else { continuous = 0; return }
        let t = Day.key()
        let seconds = usage[t, default: 0] + 10
        usage[t] = seconds
        continuous += 10
        if usage.count > 40 { usage = usage.filter { $0.key >= Day.key(-30) } }
        let minutes = seconds / 60
        if minutes != todayMinutes { todayMinutes = minutes }
        save()
        guard modal == nil, screen != .splash, screen != .onboarding else { return }
        if s.settings.breakReminder && continuous >= 20 * 60 {
            continuous = 0
            present(L.breakTitle, L.breakText, [("Breathe for a minute", { self.go(.breath) }), ("OK", {})])
        } else if s.settings.dailyLimit > 0, seconds >= s.settings.dailyLimit * 60, s.limitShownDay != t {
            s.limitShownDay = t
            present(L.limitTitle, L.limitText, [("Got it", {})])
        }
    }
}

// MARK: - Effects: particles and flying coins

@Observable
final class FX {
    struct Item: Identifiable {
        let id = UUID()
        let coin: Bool
        let from: CGPoint
        var to: CGPoint
        let born: Date
        let life: Double
        let color: Color
        let size: CGFloat
    }
    var items: [Item] = []
    var coinTarget: CGPoint = CGPoint(x: 60, y: 120)

    func burst(at p: CGPoint, count: Int = 22, colors: [Color] = [Pal.gold1, Pal.gold2, Color(hex: 0xF0D9A8)]) {
        let now = Date()
        for _ in 0..<count {
            let a = Double.random(in: 0..<(2 * .pi))
            let d = CGFloat.random(in: 30...110)
            items.append(Item(coin: false, from: p, to: CGPoint(x: p.x + cos(a) * d, y: p.y + sin(a) * d - 20),
                              born: now, life: Double.random(in: 0.6...1.1), color: colors.randomElement()!, size: CGFloat.random(in: 2...5)))
        }
        cleanup(after: 1.2)
    }

    func coins(from p: CGPoint, count: Int) {
        let now = Date()
        for i in 0..<count {
            items.append(Item(coin: true, from: CGPoint(x: p.x + CGFloat.random(in: -24...24), y: p.y + CGFloat.random(in: -10...10)),
                              to: coinTarget, born: now.addingTimeInterval(Double(i) * 0.07), life: 0.8, color: Pal.gold1, size: 22))
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { Sound.shared.play(.coin) }
        cleanup(after: 0.8 + Double(count) * 0.07 + 0.1)
    }

    private func cleanup(after s: Double) {
        DispatchQueue.main.asyncAfter(deadline: .now() + s) {
            let now = Date()
            self.items.removeAll { now.timeIntervalSince($0.born) > $0.life }
        }
    }
}
