import SwiftUI
import Charts

private struct DemoNote: View {
    @Environment(Store.self) private var store
    var body: some View {
        if store.s.demo {
            Text("Some data is a sample so you can see how it looks. You can reset it in Settings.")
                .font(Typo.body(13)).foregroundStyle(Pal.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Progress

struct ProgressScreen: View {
    @Environment(Store.self) private var store

    private struct DayAcc: Identifiable { let id: String; let label: String; let acc: Double? }

    private var days: [DayAcc] {
        let days = (-13...0).map { Day.key($0) }
        let grouped = Dictionary(grouping: store.s.memHist, by: \.day)
        return days.map { day in
            let average = grouped[day].map { rounds in
                rounds.reduce(0) { $0 + $1.acc } / Double(rounds.count) * 100
            }
            return DayAcc(id: day, label: String(Int(day.suffix(2)) ?? 0), acc: average)
        }
    }

    var body: some View {
        let week = store.s.memHist.filter { $0.day >= Day.key(-6) }
        let avg = week.isEmpty ? nil : Int((week.map(\.acc).reduce(0, +) / Double(week.count) * 100).rounded())
        VStack(spacing: 0) {
            Header(title: "Progress", back: nil)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(avg.map { "Memory accuracy: \($0)% this week" } ?? "Play a round to see the chart")
                            .font(Typo.title(20)).goldText()
                        Text("Average Pharaoh's Memory accuracy per day, last 14 days")
                            .font(Typo.body(13)).foregroundStyle(Pal.muted)
                        Chart(days) { d in
                            if let a = d.acc {
                                BarMark(x: .value("Day", d.label), y: .value("Accuracy", a))
                                    .foregroundStyle(LinearGradient(colors: [Pal.gold1, Pal.gold3], startPoint: .top, endPoint: .bottom))
                                    .cornerRadius(4)
                            } else {
                                BarMark(x: .value("Day", d.label), y: .value("Accuracy", 0))
                            }
                        }
                        .chartYScale(domain: 0...100)
                        .chartYAxis {
                            AxisMarks(values: [0, 50, 100]) { v in
                                AxisGridLine().foregroundStyle(Pal.gold3.opacity(0.3))
                                AxisValueLabel { Text("\(v.as(Int.self) ?? 0)%").foregroundStyle(Pal.muted).font(Typo.body(12)) }
                            }
                        }
                        .chartXAxis {
                            AxisMarks { v in AxisValueLabel { Text(v.as(String.self) ?? "").foregroundStyle(Pal.muted).font(Typo.body(11)) } }
                        }
                        .frame(height: 190)
                    }
                    .padding(14).stone()

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                        tile("\(store.s.impulses)", "Urges resisted", .falcon)
                        tile("\(store.s.breathSec / 60)", "Breathing minutes", .lotus)
                        tile("\(store.s.streak)", "Days in a row", .pyramid)
                        tile("\(store.s.memRounds)", "Memory rounds", .eye)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Best results").font(Typo.title(19)).goldText()
                        best(L.memory.title, "level \(store.s.memBest)")
                        best(L.pairs.title, store.s.pairsBest > 0 ? "\(store.s.pairsBest) moves" : "not yet")
                        best(L.sequence.title, store.s.seqBest > 0 ? "chain of \(store.s.seqBest)" : "not yet")
                    }
                    .padding(14).stone()

                    Text("Amulets").font(Typo.title(19)).goldText()
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 14) {
                        ForEach(Store.achievements) { a in
                            let on = a.check(store.s)
                            VStack(spacing: 5) {
                                ZStack {
                                    Circle().fill(on ? AnyShapeStyle(RadialGradient(colors: [Color(hex: 0xFFF3B8), Pal.gold2, Pal.gold3], center: UnitPoint(x: 0.35, y: 0.3), startRadius: 2, endRadius: 40)) : AnyShapeStyle(Color(hex: 0x1B1A24)))
                                    Circle().strokeBorder(on ? Pal.goldDeep : Color(hex: 0x3A3644), lineWidth: 2)
                                    SymbolView(symbol: a.symbol).padding(12).opacity(on ? 1 : 0.25).saturation(on ? 1 : 0)
                                }
                                .aspectRatio(1, contentMode: .fit)
                                Text(a.title).font(Typo.body(12, .bold)).foregroundStyle(on ? Pal.ivory : Pal.muted)
                                    .multilineTextAlignment(.center).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                                Text(a.detail).font(Typo.body(11)).foregroundStyle(Pal.muted)
                                    .multilineTextAlignment(.center).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    DemoNote()
                }
                .padding(.horizontal, 16).padding(.bottom, 100)
            }
        }
    }

    private func tile(_ v: String, _ label: String, _ s: EgyptSymbol) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                Text(v).font(Typo.display(30)).foregroundStyle(Pal.gold1).monospacedDigit()
                Text(label).font(Typo.body(13)).foregroundStyle(Pal.muted).lineLimit(2)
            }
            Spacer(minLength: 0)
            SymbolView(symbol: s).frame(width: 34).opacity(0.9)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .leading)
        .stone(14)
    }

    private func best(_ title: String, _ v: String) -> some View {
        HStack {
            Text(title).font(Typo.body(15)).foregroundStyle(Pal.ivory)
            Spacer()
            Text(v).font(Typo.body(15, .bold)).foregroundStyle(Pal.gold1)
        }
    }
}

// MARK: - Journal

struct JournalView: View {
    @Environment(Store.self) private var store
    @State private var wanted: Bool?
    @State private var resisted = false
    @State private var helped: Set<String> = []
    @State private var mood: Int?
    @State private var note = ""
    @State private var confirmDelete: UUID?
    @FocusState private var focus: Bool

    var body: some View {
        VStack(spacing: 0) {
            Header(title: "Journal", back: nil)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    form
                    Text("Scroll").font(Typo.title(20)).goldText().padding(.top, 4)
                    if store.s.journal.isEmpty {
                        Text("Empty for now. Your first entry will appear here.").font(Typo.body(15)).foregroundStyle(Pal.muted)
                    }
                    ForEach(store.s.journal) { e in entry(e) }
                    DemoNote()
                }
                .padding(.horizontal, 16).padding(.bottom, 100)
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("New entry").font(Typo.title(19)).goldText()
            Text("Did you want to gamble today?").font(Typo.body(15, .semibold)).foregroundStyle(Pal.ivory)
            HStack {
                Chip(title: "Yes", on: wanted == true) { wanted = true }
                Chip(title: "No", on: wanted == false) { wanted = false; resisted = false }
            }
            if wanted == true {
                Toggle(isOn: $resisted) { Text("I had the urge but didn't gamble").font(Typo.body(15)).foregroundStyle(Pal.ivory) }
                    .tint(Pal.turq)
            }
            Text("What helped?").font(Typo.body(15, .semibold)).foregroundStyle(Pal.ivory)
            FlowLayout {
                ForEach(L.helped, id: \.self) { h in
                    Chip(title: h, on: helped.contains(h)) { if helped.contains(h) { helped.remove(h) } else { helped.insert(h) } }
                }
            }
            Text("Mood").font(Typo.body(15, .semibold)).foregroundStyle(Pal.ivory)
            MoodPicker(mood: $mood)
            TextField("A few words about the day (optional)", text: $note, axis: .vertical)
                .lineLimit(2...5)
                .focused($focus)
                .font(Typo.body(16)).foregroundStyle(Pal.ivory)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12).fill(Pal.night))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Pal.gold3, lineWidth: 1))
            Button("Add to the scroll") { save() }
                .buttonStyle(GoldButton(wide: true))
                .disabled(wanted == nil || mood == nil)
                .opacity(wanted == nil || mood == nil ? 0.5 : 1)
            if wanted == nil || mood == nil {
                Text("Mark whether you wanted to gamble, and your mood").font(Typo.body(13)).foregroundStyle(Pal.muted)
            }
        }
        .padding(16).stone()
    }

    private func entry(_ e: JournalEntry) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(e.date.formatted(.dateTime.day().month(.wide).hour().minute()))
                        .font(Typo.title(16)).foregroundStyle(Pal.ink)
                    Text(e.wanted ? (e.resisted ? "The urge came and passed" : "Wanted to gamble") : "A calm day with no urge")
                        .font(Typo.body(14, .semibold)).foregroundStyle(e.wanted && !e.resisted ? Pal.carn : Color(hex: 0x1A6F68))
                }
                Spacer()
                MoodFace(level: e.mood).frame(width: 34)
            }
            if !e.helped.isEmpty {
                FlowLayout(spacing: 6) {
                    ForEach(e.helped, id: \.self) { h in
                        Text(h).font(Typo.body(13, .semibold)).foregroundStyle(Pal.ink)
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(Capsule().fill(Pal.gold2.opacity(0.35)))
                    }
                }
            }
            if !e.note.isEmpty { Text(e.note).font(Typo.body(15)).foregroundStyle(Pal.ink).fixedSize(horizontal: false, vertical: true) }
            HStack {
                if e.sample { Text("Sample").font(Typo.body(12, .bold)).foregroundStyle(Pal.goldDeep) }
                Spacer()
                Button(confirmDelete == e.id ? "Delete for sure?" : "Delete") {
                    if confirmDelete == e.id {
                        withAnimation { store.s.journal.removeAll { $0.id == e.id } }
                    } else {
                        confirmDelete = e.id
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { if confirmDelete == e.id { confirmDelete = nil } }
                    }
                }
                .font(Typo.body(14, .semibold)).foregroundStyle(Pal.carn).frame(minHeight: 36)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 18)
        .background(PapyrusBackground())
        .padding(.vertical, 4)
    }

    private func save() {
        guard let wanted, let mood else { return }
        let first = !store.s.journal.contains { Calendar.current.isDateInToday($0.date) && !$0.sample }
        store.s.journal.insert(JournalEntry(date: Date(), wanted: wanted, resisted: resisted, helped: Array(helped), mood: mood,
                                            note: note.trimmingCharacters(in: .whitespacesAndNewlines)), at: 0)
        if wanted && resisted { store.countImpulse() }
        if first { store.addWisdom(3, from: nil) }
        Haptic.success(); Sound.shared.play(.bell)
        if !(wanted && resisted) { store.show(toast: first ? "Saved. +3 wisdom" : "Added to the scroll") }
        self.wanted = nil; resisted = false; helped = []; self.mood = nil; note = ""; focus = false
    }
}

// MARK: - Settings

struct SettingsView: View {
    @Environment(Store.self) private var store
    @State private var confirmReset = false

    var body: some View {
        @Bindable var store = store
        VStack(spacing: 0) {
            Header(title: "Settings", back: nil)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(spacing: 0) {
                        toggle("Sound effects", $store.s.settings.sound)
                        toggle("Haptics", $store.s.settings.haptics)
                        toggle("Reduce motion", $store.s.settings.reduceMotion)
                        toggle("Remind me to take a break after 20 minutes", $store.s.settings.breakReminder, last: true)
                    }
                    .padding(.horizontal, 16).stone()

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Daily limit").font(Typo.title(18)).goldText()
                        Text("Time in the app today: \(store.todayMinutes) min").font(Typo.body(14)).foregroundStyle(Pal.muted)
                        FlowLayout {
                            ForEach([0, 15, 30, 45, 60], id: \.self) { m in
                                Chip(title: m == 0 ? "No limit" : "\(m) min", on: store.s.settings.dailyLimit == m) { store.s.settings.dailyLimit = m }
                            }
                        }
                    }
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading).stone()

                    VStack(spacing: 10) {
                        Button("Watch the intro again") { store.s.onboarded = false; store.go(.onboarding) }.buttonStyle(GhostButton(wide: true))
                        Button("Replay the tutorial") {
                            store.s.tutorialDone = false
                            store.go(.home, doors: false)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { withAnimation { store.tourStep = 0 } }
                        }
                        .buttonStyle(GhostButton(wide: true))
                        Button("What the app does") { store.go(.about) }.buttonStyle(GhostButton(wide: true))
                        Button("Reset progress") { confirmReset = true }
                            .font(Typo.body(16, .semibold)).foregroundStyle(Pal.carn).frame(minHeight: 46)
                    }

                    Text(L.disclaimer).font(Typo.body(14)).foregroundStyle(Pal.muted)
                    Text("Anubix Casino 1.0 · no money, bets or purchases").font(Typo.body(12)).foregroundStyle(Pal.muted.opacity(0.7))
                }
                .padding(.horizontal, 16).padding(.bottom, 100)
            }
        }
        .onChange(of: store.s.settings.sound) { store.applySettings() }
        .onChange(of: store.s.settings.haptics) { store.applySettings() }
        .confirmationDialog("Reset all progress?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Reset", role: .destructive) { store.resetAll(); store.show(toast: "Progress reset") }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Wisdom points, levels, journal and stats will be deleted permanently. Settings will stay.")
        }
    }

    private func toggle(_ t: String, _ b: Binding<Bool>, last: Bool = false) -> some View {
        VStack(spacing: 0) {
            Toggle(isOn: b) { Text(t).font(Typo.body(16)).foregroundStyle(Pal.ivory) }
                .tint(Pal.turq)
                .frame(minHeight: 54)
            if !last { Rectangle().fill(Pal.gold3.opacity(0.3)).frame(height: 1) }
        }
    }
}

// MARK: - I'm struggling (SOS)

struct SOSView: View {
    @Environment(Store.self) private var store
    @State private var engine = BreathEngine()
    @State private var breathDone = false
    @State private var newName = ""
    @State private var newPhone = ""

    /// US helplines.
    private static let lines: [Hotline] = [
        Hotline(name: "Gamblers Anonymous National Hotline", phone: "855-222-5542"),
        Hotline(name: "Problem gambling helpline", phone: "1-800-426-2537", note: "1-800-GAMBLER"),
        Hotline(name: "988 Suicide & Crisis Lifeline", phone: "988")
    ]

    var body: some View {
        @Bindable var store = store
        VStack(spacing: 0) {
            Header(title: "I'm struggling", back: store.sosBack) { EmptyView() }
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("This is an urge. It rises and falls like a wave. Let's ride it out together: one minute.")
                        .font(Typo.body(17)).foregroundStyle(Pal.ivory).fixedSize(horizontal: false, vertical: true)
                    VStack(spacing: 6) {
                        BreathDisk(engine: engine, size: 220)
                        Text(breathDone ? "One minute done" : engine.phaseName).font(Typo.display(24)).goldText()
                        if breathDone {
                            Text("Has the wave gone down?").font(Typo.body(16)).foregroundStyle(Pal.ivory)
                            HStack {
                                Button("The urge passed") { store.countImpulse(); breathDone = false; restart() }.buttonStyle(GoldButton())
                                Button("One more minute") { breathDone = false; restart() }.buttonStyle(GhostButton())
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)

                    section("A note to myself") {
                        TextField("Why I want to stop…", text: $store.s.reason, axis: .vertical)
                            .lineLimit(3...6)
                            .font(Typo.body(16)).foregroundStyle(Pal.ivory)
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Pal.night))
                            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Pal.gold3, lineWidth: 1))
                        Text("Saved automatically").font(Typo.body(13)).foregroundStyle(Pal.muted)
                    }

                    section("Call someone close") {
                        HStack {
                            field("Name", $store.s.closeName)
                            field("Phone", $store.s.closePhone).keyboardType(.phonePad)
                        }
                        if !store.s.closePhone.isEmpty, let url = tel(store.s.closePhone) {
                            Link(destination: url) {
                                Label("Call \(store.s.closeName.isEmpty ? "" : store.s.closeName) (\(store.s.closePhone))", systemImage: "phone.fill")
                            }
                            .buttonStyle(GoldButton(wide: true))
                        }
                    }

                    section("Helplines") {
                        ForEach(Self.lines) { h in line(h, custom: false) }
                        ForEach(store.s.customLines) { h in line(h, custom: true) }
                        Link(destination: URL(string: "https://www.gamblersanonymous.org")!) {
                            Label("Gamblers Anonymous: support groups", systemImage: "person.3.fill")
                                .font(Typo.body(15, .semibold)).foregroundStyle(Pal.turq)
                        }
                        .frame(minHeight: 44)
                        DisclosureGroup("Add your own number") {
                            VStack(spacing: 8) {
                                HStack { field("Label", $newName); field("Number", $newPhone).keyboardType(.phonePad) }
                                Button("Add") {
                                    guard !newPhone.isEmpty else { return }
                                    store.s.customLines.append(Hotline(name: newName.isEmpty ? "My number" : newName, phone: newPhone))
                                    newName = ""; newPhone = ""
                                }
                                .buttonStyle(GhostButton(wide: true))
                            }
                            .padding(.top, 8)
                        }
                        .tint(Pal.gold1).font(Typo.body(15, .semibold)).foregroundStyle(Pal.ivory)
                        Text("US helpline numbers. You can add your own.").font(Typo.body(13)).foregroundStyle(Pal.muted)
                    }

                    Text(L.disclaimer).font(Typo.body(14)).foregroundStyle(Pal.muted)
                }
                .padding(.horizontal, 16).padding(.bottom, 30)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .onAppear { restart() }
        .onDisappear { engine.stop() }
    }

    private func restart() {
        engine.start(.sos, total: 60) { _ in withAnimation { breathDone = true }; Sound.shared.play(.bell) }
    }

    private func tel(_ p: String) -> URL? { URL(string: "tel:" + p.filter { $0.isNumber || $0 == "+" }) }

    private func section<C: View>(_ title: String, @ViewBuilder _ c: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(Typo.title(19)).goldText()
            c()
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).stone()
    }

    private func field(_ p: String, _ b: Binding<String>) -> some View {
        TextField(p, text: b)
            .font(Typo.body(16)).foregroundStyle(Pal.ivory)
            .padding(.horizontal, 12).frame(minHeight: 46)
            .background(RoundedRectangle(cornerRadius: 12).fill(Pal.night))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Pal.gold3, lineWidth: 1))
    }

    private func line(_ h: Hotline, custom: Bool) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(h.name).font(Typo.body(15, .semibold)).foregroundStyle(Pal.ivory)
                Text(h.note.isEmpty ? h.phone : "\(h.phone), \(h.note)").font(Typo.body(14)).foregroundStyle(Pal.gold1).textSelection(.enabled)
            }
            Spacer()
            if custom {
                Button { store.s.customLines.removeAll { $0.id == h.id } } label: { Image(systemName: "trash") }
                    .foregroundStyle(Pal.carn).frame(width: 44, height: 44).accessibilityLabel("Delete number")
            }
            if let url = tel(h.phone) {
                Link(destination: url) { Image(systemName: "phone.fill").foregroundStyle(Pal.ink) }
                    .frame(width: 44, height: 44).background(Circle().fill(Pal.gold))
                    .accessibilityLabel("Call: \(h.name)")
            }
        }
        .padding(.vertical, 4)
    }
}
