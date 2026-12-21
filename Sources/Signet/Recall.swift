import AppKit
import SwiftUI

/// Finds what you worked on in the last 7 days: page titles and addresses, documents, windows, notes.
enum HistorySearch {
    struct Hit: Identifiable {
        let thread: WorkThread
        /// The traces that match, most used first (empty when only the note matched).
        let traces: [Trace]
        var id: UUID { thread.id }
    }

    static func fold(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
    }

    /// Threads where every word of `query` is found (in one trace, or in the note), newest first.
    static func search(_ threads: [WorkThread], query: String, limit: Int = 30) -> [Hit] {
        let words = fold(query).split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return [] }
        func matches(_ text: String) -> Bool {
            let t = fold(text)
            return words.allSatisfy { t.contains($0) }
        }
        var hits: [Hit] = []
        for thread in threads.sorted(by: { $0.end > $1.end }) {
            let traces = thread.ranked.filter { matches("\($0.title) \($0.label) \($0.url ?? "") \($0.appName)") }
            if !traces.isEmpty || matches(thread.note ?? "") { hits.append(Hit(thread: thread, traces: traces)) }
            if hits.count == limit { break }
        }
        return hits
    }
}

/// The day in numbers: time per thread and per app.
struct DaySummary: Equatable {
    struct Line: Equatable {
        let title: String
        let start: Date
        let seconds: TimeInterval
    }
    let day: Date
    let total: TimeInterval
    let threads: [Line]
    let apps: [(name: String, seconds: TimeInterval)]

    static func == (a: DaySummary, b: DaySummary) -> Bool {
        a.day == b.day && a.total == b.total && a.threads == b.threads && a.apps.map(\.name) == b.apps.map(\.name)
    }

    /// The threads of `day` (that ended that day), in the order they happened.
    static func make(_ threads: [WorkThread], day: Date, calendar: Calendar = .current) -> DaySummary {
        let start = calendar.startOfDay(for: day)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
        let list = threads.filter { $0.end >= start && $0.end < end && $0.duration >= 60 }.sorted { $0.start < $1.start }
        var apps: [String: TimeInterval] = [:]
        for thread in list { for (name, s) in thread.appsByTime { apps[name, default: 0] += s } }
        return DaySummary(day: start, total: list.reduce(0) { $0 + $1.duration },
                          threads: list.map { Line(title: $0.title, start: $0.start, seconds: $0.duration) },
                          apps: apps.sorted { $0.value > $1.value }.map { ($0.key, $0.value) })
    }

    /// The summary as text, ready to paste in a timesheet or a message.
    var text: String {
        var lines = [S.daySummaryTitle(day.formatted(date: .complete, time: .omitted)), S.dayTotal(Durations.short(total)), ""]
        for t in threads { lines.append("- \(t.start.formatted(date: .omitted, time: .shortened)) · \(Durations.short(t.seconds)) · \(t.title)") }
        if !apps.isEmpty {
            lines.append("")
            lines.append(apps.prefix(5).map { "\($0.name) \(Durations.short($0.seconds))" }.joined(separator: " · "))
        }
        return lines.joined(separator: "\n")
    }
}

/// Opens the day's summary in a small window, by hand or at the chosen hour.
@MainActor
final class SummaryController {
    private var window: NSWindow?
    private let tracker: Tracker
    private var timer: Timer?
    private var shownFor: Date?

    init(tracker: Tracker) {
        self.tracker = tracker
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    func show() {
        let summary = DaySummary.make(tracker.threads + [tracker.current], day: Date())
        let view = DaySummaryView(summary: summary) { [weak self] in self?.window?.close() }
        if let window {
            window.contentView = NSHostingView(rootView: view)
        } else {
            let w = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 420, height: 460), styleMask: [.titled, .closable, .resizable],
                             backing: .buffered, defer: false)
            w.isReleasedWhenClosed = false
            w.title = S.daySummaryMenu
            w.contentView = NSHostingView(rootView: view)
            w.center()
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    /// At the chosen hour, once a day, when at least 30 minutes of work were followed.
    private func tick() {
        let prefs = Prefs.shared
        guard prefs.daySummary, !tracker.paused else { return }
        let now = Date(), calendar = Calendar.current
        let minutes = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
        guard minutes >= prefs.daySummaryMinute, shownFor.map({ !calendar.isDate($0, inSameDayAs: now) }) ?? true else { return }
        shownFor = now
        if DaySummary.make(tracker.threads + [tracker.current], day: now).total >= 30 * 60 { show() }
    }
}

struct DaySummaryView: View {
    let summary: DaySummary
    let close: () -> Void
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(summary.day.formatted(date: .complete, time: .omitted)).font(.headline)
            Text(S.dayTotal(Durations.short(summary.total))).font(.system(size: 26, weight: .semibold, design: .rounded))
            if summary.threads.isEmpty {
                Text(S.dayNothing).foregroundStyle(.secondary)
            } else {
                let longest = max(1, summary.threads.map(\.seconds).max() ?? 1)
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(summary.threads.enumerated()), id: \.offset) { _, line in
                            VStack(alignment: .leading, spacing: 3) {
                                HStack {
                                    Text(line.title).lineLimit(1)
                                    Spacer()
                                    Text(Durations.short(line.seconds)).monospacedDigit().foregroundStyle(.secondary)
                                }
                                GeometryReader { g in
                                    Capsule().fill(Color.accentColor.opacity(0.7))
                                        .frame(width: max(4, g.size.width * line.seconds / longest), height: 5)
                                }
                                .frame(height: 5)
                                Text(line.start.formatted(date: .omitted, time: .shortened)).font(.caption2).foregroundStyle(.tertiary)
                            }
                        }
                    }
                }
                if !summary.apps.isEmpty {
                    Text(summary.apps.prefix(4).map { "\($0.name) \(Durations.short($0.seconds))" }.joined(separator: " · "))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            HStack {
                Button(copied ? S.copied : S.copySummary) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(summary.text, forType: .string)
                    copied = true
                }
                .disabled(summary.threads.isEmpty)
                Spacer()
                Button(S.close, action: close).keyboardShortcut(.cancelAction)
            }
        }
        .padding(18)
        .frame(minWidth: 380, minHeight: 300)
    }
}
