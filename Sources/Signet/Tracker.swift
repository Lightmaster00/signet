import AppKit
import ApplicationServices
import Combine

/// Follows what you work on, on its own, and notices when you get pulled away.
@MainActor
final class Tracker: ObservableObject {
    @Published private(set) var threads: [WorkThread] = []
    @Published private(set) var current: WorkThread
    @Published private(set) var paused = false

    /// Called when you come back from an interruption, with the thread you left.
    var onReturn: ((WorkThread, TimeInterval) -> Void)?

    private let prefs = Prefs.shared
    private let store = Store()
    private var timer: Timer?
    private var presence = PresenceClock()
    private var lastTick = Date()
    private var locked = false
    private var callSince: Date?
    private var bag = Set<AnyCancellable>()
    private let tick: TimeInterval = 5

    static let callApps: Set<String> = [
        "com.apple.FaceTime", "us.zoom.xos", "com.microsoft.teams", "com.microsoft.teams2",
        "com.cisco.webexmeetingsapp", "com.hnc.Discord", "com.tinyspeck.slackmacgap.huddle",
    ]
    static let browsers: [String: String] = [
        "com.apple.Safari": "safari", "com.google.Chrome": "chromium", "company.thebrowser.Browser": "chromium",
        "com.brave.Browser": "chromium", "com.microsoft.edgemac": "chromium", "com.vivaldi.Vivaldi": "chromium",
    ]

    init() {
        current = WorkThread(start: Date(), end: Date())
        threads = store.loadThreads()
        timer = Timer.scheduledTimer(withTimeInterval: tick, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.sample() }
        }
        let ws = NSWorkspace.shared.notificationCenter
        ws.publisher(for: NSWorkspace.willSleepNotification)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.interrupt(.sleep) } }.store(in: &bag)
        ws.publisher(for: NSWorkspace.didWakeNotification)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.cameBack(after: .sleep) } }.store(in: &bag)
        let dnc = DistributedNotificationCenter.default()
        dnc.publisher(for: Notification.Name("com.apple.screenIsLocked"))
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.locked = true; self?.interrupt(.locked) } }.store(in: &bag)
        dnc.publisher(for: Notification.Name("com.apple.screenIsUnlocked"))
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.locked = false; self?.cameBack(after: .locked) } }.store(in: &bag)
        NotificationCenter.default.publisher(for: .signetForget)
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.threads = []
                    self?.current = WorkThread(start: Date(), end: Date())
                    self?.save()
                }
            }
            .store(in: &bag)
        NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.closeCurrent(nil) } }.store(in: &bag)
    }

    func setPaused(_ value: Bool) {
        paused = value
        if value { closeCurrent(nil) }
    }

    /// The thread to show for "Where you left off": the current one if it has content, else the last one.
    var lastThread: WorkThread? {
        if current.duration >= 60 { return current }
        return threads.last
    }

    var today: [WorkThread] {
        let start = Calendar.current.startOfDay(for: Date())
        var list = threads.filter { $0.end >= start }
        if current.duration >= 60 { list.append(current) }
        return list.reversed()
    }

    // MARK: Notes

    func leaveNote(_ text: String) {
        let note = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !note.isEmpty else { return }
        current.note = note
        current.end = Date()
        store.addTasks(TaskItem.extract(from: note), source: current.title)
        save()
    }

    func markRestored(_ id: UUID) {
        if let i = threads.firstIndex(where: { $0.id == id }) { threads[i].restored = true; save() }
    }

    // MARK: Sampling

    private func sample() {
        let now = Date()
        let elapsed = min(now.timeIntervalSince(lastTick), tick * 2)
        lastTick = now
        guard !paused, !locked else { return }

        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
        let threshold = prefs.awayMinutes * 60
        if let away = presence.update(idle: idle, now: now, threshold: threshold) {
            // Back after a while: what you did before stays in its own thread.
            current.end = now.addingTimeInterval(-away)
            closeCurrent(.away)
            if let last = threads.last { onReturn?(last, away) }
            return
        }
        guard idle < 120 else { return }   // reading or thinking for 2 min still counts as work; beyond that, not

        guard let app = NSWorkspace.shared.frontmostApplication, let bundleID = app.bundleIdentifier,
              bundleID != Bundle.main.bundleIdentifier else { return }
        guard !prefs.excludedApps.contains(bundleID) else { return }

        // Calls: being on a call for 2 min counts as an interruption.
        if Self.callApps.contains(bundleID) {
            if callSince == nil { callSince = now }
            return
        }
        if let since = callSince {
            callSince = nil
            let length = now.timeIntervalSince(since)
            if length >= 120 {
                closeCurrent(.call)
                if let last = threads.last { onReturn?(last, length) }
            }
        }

        current.record(Self.describe(app: app, bundleID: bundleID, followTabs: prefs.followBrowserTabs), seconds: elapsed, at: now)
        if Int(now.timeIntervalSince1970) % 60 < Int(tick) { save() }
    }

    private func interrupt(_ reason: Interruption) {
        closeCurrent(reason)
    }

    private func cameBack(after reason: Interruption) {
        lastTick = Date()
        guard let last = threads.last, last.interruption == reason else { return }
        let away = Date().timeIntervalSince(last.end)
        if away >= prefs.awayMinutes * 60 { onReturn?(last, away) }
    }

    private func closeCurrent(_ reason: Interruption?) {
        if current.duration >= 60 || current.note != nil {
            current.interruption = reason
            threads.append(current)
            threads.removeAll { $0.end < Date().addingTimeInterval(-7 * 86_400) }
        }
        current = WorkThread(start: Date(), end: Date())
        save()
    }

    private func save() {
        var all = threads
        if current.duration > 0 || current.note != nil { all.append(current) }
        store.saveThreads(all)
    }

    // MARK: What's in front

    static func describe(app: NSRunningApplication, bundleID: String, followTabs: Bool) -> Trace {
        let name = app.localizedName ?? bundleID
        var title = ""
        var document: String?
        if Permissions.accessibility {
            let element = AXUIElementCreateApplication(app.processIdentifier)
            AXUIElementSetMessagingTimeout(element, 0.25)
            var window: CFTypeRef?
            if AXUIElementCopyAttributeValue(element, kAXFocusedWindowAttribute as CFString, &window) == .success,
               let window, CFGetTypeID(window) == AXUIElementGetTypeID() {
                let w = window as! AXUIElement
                var value: CFTypeRef?
                if AXUIElementCopyAttributeValue(w, kAXTitleAttribute as CFString, &value) == .success { title = value as? String ?? "" }
                if AXUIElementCopyAttributeValue(w, kAXDocumentAttribute as CFString, &value) == .success,
                   let doc = value as? String, doc.hasPrefix("file://") { document = doc }
            }
        }
        if followTabs, let flavor = browsers[bundleID], let url = browserURL(bundleID: bundleID, flavor: flavor),
           url.hasPrefix("http") {
            return Trace(kind: .web, bundleID: bundleID, appName: name, title: title, url: url)
        }
        if let document {
            return Trace(kind: .document, bundleID: bundleID, appName: name, title: title, url: document)
        }
        return Trace(kind: .app, bundleID: bundleID, appName: name, title: title, url: nil)
    }

    /// Current tab's address (asks once for permission to control the browser).
    private static func browserURL(bundleID: String, flavor: String) -> String? {
        let source = flavor == "safari"
            ? "tell application id \"\(bundleID)\" to if (count of windows) > 0 then return URL of current tab of front window"
            : "tell application id \"\(bundleID)\" to if (count of windows) > 0 then return URL of active tab of front window"
        var error: NSDictionary?
        let result = NSAppleScript(source: source)?.executeAndReturnError(&error)
        return error == nil ? result?.stringValue : nil
    }
}

/// Everything stays on this Mac, in ~/Library/Application Support/Signet.
final class Store {
    private let folder: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let url = base.appendingPathComponent("Signet", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    private var threadsURL: URL { folder.appendingPathComponent("threads.json") }
    private var tasksURL: URL { folder.appendingPathComponent("tasks.json") }

    func loadThreads() -> [WorkThread] {
        guard let data = try? Data(contentsOf: threadsURL) else { return [] }
        return (try? decoder.decode([WorkThread].self, from: data)) ?? []
    }

    func saveThreads(_ threads: [WorkThread]) {
        if let data = try? encoder.encode(threads) { try? data.write(to: threadsURL, options: .atomic) }
    }

    func loadTasks() -> [TaskItem] {
        guard let data = try? Data(contentsOf: tasksURL) else { return [] }
        return (try? decoder.decode([TaskItem].self, from: data)) ?? []
    }

    func saveTasks(_ tasks: [TaskItem]) {
        if let data = try? encoder.encode(tasks) { try? data.write(to: tasksURL, options: .atomic) }
        NotificationCenter.default.post(name: .signetTasksChanged, object: nil)
    }

    func addTasks(_ texts: [String], source: String) {
        guard !texts.isEmpty else { return }
        var tasks = loadTasks()
        for text in texts where !tasks.contains(where: { $0.text == text && !$0.done }) {
            tasks.append(TaskItem(text: text, source: source))
        }
        saveTasks(tasks)
    }

    private var encoder: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }

    private var decoder: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }
}

extension Notification.Name {
    static let signetTasksChanged = Notification.Name("SignetTasksChanged")
    static let signetForget = Notification.Name("SignetForget")
}
