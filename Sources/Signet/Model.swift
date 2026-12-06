import Foundation

/// Something you used: an app window, a web page or a document.
struct Trace: Codable, Hashable, Identifiable {
    enum Kind: String, Codable { case app, web, document }

    var kind: Kind
    var bundleID: String
    var appName: String
    var title: String
    /// Web address or file URL.
    var url: String?
    var seconds: Double = 0
    var lastSeen = Date()

    var id: String { Self.key(kind: kind, bundleID: bundleID, title: title, url: url) }

    var label: String {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty { return t }
        if let url, let host = URL(string: url)?.host { return host }
        if let url { return (url as NSString).lastPathComponent }
        return appName
    }

    /// Same page / same document / same window = same trace.
    static func key(kind: Kind, bundleID: String, title: String, url: String?) -> String {
        switch kind {
        case .web: return "web|" + normalize(url ?? title)
        case .document: return "doc|" + (url ?? title)
        case .app: return "app|\(bundleID)|\(title)"
        }
    }

    /// Drops the fragment and trailing slash, so "a.com/x#y" and "a.com/x/" are one page.
    static func normalize(_ url: String) -> String {
        var s = url
        if let hash = s.firstIndex(of: "#") { s = String(s[..<hash]) }
        while s.hasSuffix("/") { s.removeLast() }
        return s
    }
}

/// Why a stretch of work ended.
enum Interruption: String, Codable {
    case away, locked, sleep, call
}

/// A stretch of work between two interruptions.
struct WorkThread: Codable, Identifiable, Hashable {
    var id = UUID()
    var start: Date
    var end: Date
    var traces: [Trace] = []
    var note: String?
    var interruption: Interruption?
    var restored = false

    var duration: TimeInterval { traces.reduce(0) { $0 + $1.seconds } }

    /// Most used first.
    var ranked: [Trace] { traces.sorted { $0.seconds > $1.seconds } }

    mutating func record(_ trace: Trace, seconds: Double, at date: Date) {
        if let i = traces.firstIndex(where: { $0.id == trace.id }) {
            traces[i].seconds += seconds
            traces[i].lastSeen = date
            if !trace.title.isEmpty { traces[i].title = trace.title }
        } else {
            var t = trace
            t.seconds = seconds
            t.lastSeen = date
            traces.append(t)
        }
        end = date
    }

    /// Title: the note's first line, or what you spent the most time on.
    var title: String {
        if let note, let line = note.split(separator: "\n").first, !line.trimmingCharacters(in: .whitespaces).isEmpty {
            return String(line)
        }
        if let top = ranked.first { return "\(top.appName) — \(top.label)" }
        return S.untitledThread
    }

    /// Apps by time spent, for the one-line summary.
    var appsByTime: [(name: String, seconds: Double)] {
        var totals: [String: Double] = [:]
        for t in traces { totals[t.appName, default: 0] += t.seconds }
        return totals.sorted { $0.value > $1.value }.map { ($0.key, $0.value) }
    }

    /// "45 min, mostly in Xcode and Safari (3 pages)."
    var summary: String {
        let apps = appsByTime.prefix(2).map(\.name)
        let pages = traces.filter { $0.kind == .web }.count
        return S.summary(Durations.short(duration), apps: apps, pages: pages)
    }

    /// What "Return to where you were" reopens: the last things you used, most recent first.
    func toRestore(limit: Int = 6) -> [Trace] {
        let meaningful = traces.filter { $0.seconds >= 10 }
        var seenApps = Set<String>()
        var result: [Trace] = []
        for t in meaningful.sorted(by: { $0.lastSeen > $1.lastSeen }) {
            if t.kind == .app {
                // One entry per app is enough to bring it back.
                guard !seenApps.contains(t.bundleID) else { continue }
                seenApps.insert(t.bundleID)
            }
            result.append(t)
            if result.count == limit { break }
        }
        return result
    }
}

/// A to-do kept by Signet.
struct TaskItem: Codable, Identifiable, Hashable {
    var id = UUID()
    var text: String
    var done = false
    var created = Date()
    var source: String?

    /// Lines of a note that look like tasks ("- …", "• …", "[ ] …", "TODO …").
    static func extract(from note: String) -> [String] {
        note.split(separator: "\n").compactMap { raw in
            let line = raw.trimmingCharacters(in: .whitespaces)
            for prefix in ["- [ ] ", "[ ] ", "- ", "• ", "* "] where line.hasPrefix(prefix) {
                let text = line.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces)
                return text.isEmpty ? nil : text
            }
            if line.uppercased().hasPrefix("TODO") {
                let text = line.dropFirst(4).trimmingCharacters(in: CharacterSet(charactersIn: " :-"))
                return text.isEmpty ? nil : text
            }
            return nil
        }
    }
}

/// Decides when you've been away (pure logic, tested).
struct PresenceClock: Equatable {
    var awayStarted: Date?

    /// Returns how long you were away when you come back, otherwise nil.
    mutating func update(idle: TimeInterval, now: Date, threshold: TimeInterval) -> TimeInterval? {
        if idle >= threshold {
            if awayStarted == nil { awayStarted = now.addingTimeInterval(-idle) }
            return nil
        }
        if let started = awayStarted, idle < 5 {
            awayStarted = nil
            return now.timeIntervalSince(started)
        }
        return nil
    }
}
