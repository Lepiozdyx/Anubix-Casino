import Foundation

/// All interface text in one place (localization file).
enum L {
    static let appName = "Anubix Casino"
    static let tagline = "Play with your mind, not with luck"
    static let disclaimer = "Anubix is not a substitute for professional help. If gambling is harming your life, reach out to a specialist or a helpline."

    struct Slide { let title: String; let text: String }
    static let onboarding: [Slide] = [
        Slide(title: "Welcome to Anubix",
              text: "The familiar world of slots, but here you don't lose, you gain: memory, calm and control."),
        Slide(title: "Train your memory",
              text: "Short games for remembering sequences and pairs. 5 minutes a day and your mind gets sharper."),
        Slide(title: "Calm instead of thrill",
              text: "When you feel the pull of real slots, open Anubix. Breathing, a calm rhythm, no bets and no money."),
        Slide(title: "You are in control",
              text: "There is no money, no betting and no random wins here. The result depends only on you. We track your progress and remind you to take breaks.")
    ]
    static let next = "Next"
    static let back = "Back"
    static let skip = "Skip"
    static let enterTemple = "Enter the temple"

    // Tutorial
    struct TourStep { let text: String; let trial: Bool }
    static let tour: [TourStep] = [
        TourStep(text: "These are wisdom points. They aren't money: you can't buy, bet or lose them. They only grow with correct answers and completed practices.", trial: false),
        TourStep(text: "Pharaoh's Memory is the main hall. The reels show symbols, then stones cover them. You have to recall what was underneath. Shall we try with three symbols?", trial: true),
        TourStep(text: "Ra's Breath is for moments when you feel the urge to gamble. The sun disc grows as you breathe in and shrinks as you breathe out. The 4-7-8 rhythm helps you calm down in a couple of minutes.", trial: false),
        TourStep(text: "Here is your progress: daily memory accuracy, urges resisted, breathing minutes and achievement amulets.", trial: false),
        TourStep(text: "The \"I'm struggling\" button is always in the corner. It opens a minute of breathing, your note to yourself and helpline numbers.", trial: false)
    ]
    static let tryRound = "Trial round"
    static let further = "Continue"
    static let finish = "Done"

    // Modes
    struct Mode { let title: String; let sub: String; let tag: String }
    static let memory = Mode(title: "Pharaoh's Memory", sub: "Memorize the symbols and restore the line", tag: "Main hall")
    static let pairs = Mode(title: "Tomb Pairs", sub: "Find 8 pairs under the slabs", tag: "Attention")
    static let sequence = Mode(title: "Ra's Sequence", sub: "Repeat the chain of flashes", tag: "Memory")
    static let breath = Mode(title: "Ra's Breath", sub: "4-7-8 or box breathing", tag: "Anti-stress")
    static let calm = Mode(title: "Calm Reels", sub: "Slow spinning and words of support", tag: "Meditation")

    static let ranks: [(String, Int)] = [("Scribe", 0), ("Priest", 100), ("Vizier", 300), ("High Priest", 600), ("Gatekeeper", 1000), ("Pharaoh", 1600)]

    static let affirmations = [
        "The urge will pass in 10 minutes. You are stronger than it.",
        "Money left in your pocket is already a win.",
        "A craving is a wave, not a command. Breathe slowly.",
        "Every day without a bet is a stone in your pyramid.",
        "Boredom and anxiety pass. Decisions remain.",
        "Not every urge needs an answer.",
        "Call someone you care about. Just to talk.",
        "Today, one right step is enough.",
        "The Nile flows slowly, but it reaches the sea.",
        "Strength is knowing when to leave the table.",
        "Notice the craving. Name it. Let it go.",
        "Your worth isn't measured by winning."
    ]

    static let moods = ["Storm", "Anxious", "Steady", "Calm", "Clear"]
    static let helped = ["Ra's Breath", "Memory game", "A walk", "Talking to someone close", "Water and food", "Sleep"]

    static let breakTitle = "Time for a pause"
    static let breakText = "You've been in the temple for 20 minutes. Stand up, drink some water, look into the distance. The reels will wait."
    static let limitTitle = "Daily limit"
    static let limitText = "The time you planned for today is up. A good moment to stop."

    struct AboutItem { let symbol: EgyptSymbol; let title: String; let text: String }
    static let about: [AboutItem] = [
        AboutItem(symbol: .eye, title: "Trains working memory",
                  text: "Holding 3 to 15 symbols in mind takes the same effort as planning and self-control. The difficulty grows with you."),
        AboutItem(symbol: .scarab, title: "Shifts your attention",
                  text: "When you feel the pull to bet, your hands already know the way to the reels. Anubix gives you a familiar action with nothing to lose, and the urge has time to fade."),
        AboutItem(symbol: .ra, title: "Eases anxiety through breathing",
                  text: "The 4-7-8 rhythm lengthens the exhale. Two or three minutes, and the wave of tension usually recedes."),
        AboutItem(symbol: .papyrus, title: "Keeps a journal of wins",
                  text: "Note your urges and what helped. Over time you'll see what works for you.")
    ]
    static let notHere = ["Money and purchases", "Bets and chips", "Random rewards", "Autospin and \"near misses\""]
}
