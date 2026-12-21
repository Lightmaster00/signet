import Foundation

enum PrefKey {
    static let skippedVersion = "skippedVersion"
}

@MainActor
final class Prefs: ObservableObject {
    static let shared = Prefs()

    private let d = UserDefaults.standard

    /// Away this long = an interruption (minutes).
    @Published var awayMinutes: Double { didSet { d.set(awayMinutes, forKey: "awayMinutes") } }
    @Published var smartReturn: Bool { didSet { d.set(smartReturn, forKey: "smartReturn") } }
    @Published var followBrowserTabs: Bool { didSet { d.set(followBrowserTabs, forKey: "followBrowserTabs") } }
    @Published var showAgents: Bool { didSet { d.set(showAgents, forKey: "showAgents") } }
    @Published var excludedApps: [String] { didSet { d.set(excludedApps, forKey: "excludedApps") } }
    @Published var hotkeysEnabled: Bool { didSet { d.set(hotkeysEnabled, forKey: "hotkeysEnabled") } }
    @Published var autoCheckUpdates: Bool { didSet { d.set(autoCheckUpdates, forKey: "autoCheckUpdates") } }
    @Published var onboarded: Bool { didSet { d.set(onboarded, forKey: "onboarded") } }
    /// Open the day's summary by itself at the end of the day.
    @Published var daySummary: Bool { didSet { d.set(daySummary, forKey: "daySummary") } }
    /// When, in minutes after midnight.
    @Published var daySummaryMinute: Int { didSet { d.set(daySummaryMinute, forKey: "daySummaryMinute") } }

    static let defaultExcluded = [
        "com.1password.1password", "com.agilebits.onepassword7", "com.bitwarden.desktop",
        "com.apple.keychainaccess", "com.apple.Passwords",
    ]

    private init() {
        let d = UserDefaults.standard
        func bool(_ key: String, _ fallback: Bool) -> Bool { d.object(forKey: key) as? Bool ?? fallback }
        awayMinutes = d.object(forKey: "awayMinutes") as? Double ?? 5
        smartReturn = bool("smartReturn", true)
        followBrowserTabs = bool("followBrowserTabs", true)
        showAgents = bool("showAgents", true)
        excludedApps = d.stringArray(forKey: "excludedApps") ?? Self.defaultExcluded
        hotkeysEnabled = bool("hotkeysEnabled", true)
        autoCheckUpdates = bool("autoCheckUpdates", true)
        onboarded = bool("onboarded", false)
        daySummary = bool("daySummary", true)
        daySummaryMinute = d.object(forKey: "daySummaryMinute") as? Int ?? 18 * 60
    }
}
