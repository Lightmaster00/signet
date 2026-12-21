import AppKit
import Combine
import SwiftUI

/// Tasks and waiting agents, shared by the panels.
@MainActor
final class Waiting: ObservableObject {
    @Published private(set) var tasks: [TaskItem] = []
    @Published private(set) var agents: [WaitingAgent] = []
    private let store = Store()
    private var bag = Set<AnyCancellable>()
    private var timer: Timer?

    init() {
        reload()
        NotificationCenter.default.publisher(for: .signetTasksChanged)
            .sink { [weak self] _ in DispatchQueue.main.async { self?.tasks = self?.store.loadTasks() ?? [] } }
            .store(in: &bag)
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshAgents() }
        }
    }

    var openTasks: [TaskItem] { tasks.filter { !$0.done } }

    func reload() {
        tasks = store.loadTasks()
        refreshAgents()
    }

    func refreshAgents() {
        guard Prefs.shared.showAgents else { agents = []; return }
        DispatchQueue.global(qos: .utility).async {
            let found = AgentScan.scan()
            DispatchQueue.main.async { [weak self] in self?.agents = found }
        }
    }

    func add(_ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        tasks.append(TaskItem(text: t))
        store.saveTasks(tasks)
    }

    func toggle(_ id: UUID) {
        guard let i = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[i].done.toggle()
        // Done tasks are kept a day, then forgotten.
        tasks.removeAll { $0.done && $0.created < Date().addingTimeInterval(-86_400) && $0.id != id }
        store.saveTasks(tasks)
    }

    func remove(_ id: UUID) {
        tasks.removeAll { $0.id == id }
        store.saveTasks(tasks)
    }
}

// MARK: - Smart Return

@MainActor
final class ReturnController {
    private var panel: FloatingPanel?
    private let tracker: Tracker
    private let waiting: Waiting

    init(tracker: Tracker, waiting: Waiting) {
        self.tracker = tracker
        self.waiting = waiting
    }

    var isShown: Bool { panel != nil }

    func show(_ thread: WorkThread, away: TimeInterval?) {
        close()
        waiting.refreshAgents()
        let view = ReturnCard(thread: thread, away: away, waiting: waiting,
                              restore: { [weak self] traces in
                                  Restorer.restore(traces)
                                  self?.tracker.markRestored(thread.id)
                                  self?.close()
                              },
                              dismiss: { [weak self] in self?.close() })
        let host = FirstMouseHostingView(rootView: view)
        let size = host.fittingSize
        host.frame = CGRect(origin: .zero, size: size)
        let p = FloatingPanel(size: size)
        p.contentView = host
        let vf = NSScreen.underMouse.visibleFrame
        p.setFrameOrigin(CGPoint(x: vf.maxX - size.width - 6, y: vf.maxY - size.height - 6))
        p.alphaValue = 0
        p.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { $0.duration = 0.2; p.animator().alphaValue = 1 }
        panel = p
    }

    func close() {
        panel?.orderOut(nil)
        panel = nil
    }
}

struct ReturnCard: View {
    let thread: WorkThread
    let away: TimeInterval?
    @ObservedObject var waiting: Waiting
    let restore: ([Trace]) -> Void
    let dismiss: () -> Void
    @State private var unchecked = Set<String>()

    var body: some View {
        let items = thread.toRestore()
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(S.whereYouLeftOff.uppercased()).font(.system(size: 10.5, weight: .bold)).foregroundStyle(.secondary)
                if let away {
                    Text("· " + S.ago(Durations.short(away))).font(.system(size: 10.5, weight: .bold)).foregroundStyle(.secondary)
                }
                Spacer()
                Button(action: dismiss) { Image(systemName: "xmark") }.buttonStyle(.borderless)
            }
            Text(thread.title).font(.system(size: 17, weight: .semibold)).lineLimit(2)
            if let note = thread.note {
                Text("“\(note)”").font(.callout.italic()).foregroundStyle(.secondary).lineLimit(4)
            }
            Text(thread.summary).font(.callout).foregroundStyle(.secondary)

            if !items.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(S.willReopen).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    ForEach(items) { trace in
                        Toggle(isOn: Binding(
                            get: { !unchecked.contains(trace.id) },
                            set: { on in if on { unchecked.remove(trace.id) } else { unchecked.insert(trace.id) } })) {
                            HStack(spacing: 8) {
                                Image(nsImage: Restorer.icon(for: trace)).resizable().frame(width: 16, height: 16)
                                Text(trace.label).lineLimit(1)
                                Spacer()
                                Text(trace.appName).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                        .toggleStyle(.checkbox)
                    }
                }
            }

            HStack {
                Button(S.doneShowNext, action: dismiss)
                Spacer()
                Button(S.returnToWork) { restore(items.filter { !unchecked.contains($0.id) }) }
                    .keyboardShortcut(.defaultAction)
                    .disabled(items.isEmpty)
            }

            if !waiting.agents.isEmpty || !waiting.openTasks.isEmpty {
                Divider()
                WaitingList(waiting: waiting, limit: 4)
            }
        }
        .padding(16)
        .frame(width: 380)
        .hudBackground(cornerRadius: 16)
        .padding(12)
    }
}

/// "Waiting on you": agents and tasks.
struct WaitingList: View {
    @ObservedObject var waiting: Waiting
    var limit = 6

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(S.waitingOnYou.uppercased() + "  \(waiting.agents.count + waiting.openTasks.count)")
                .font(.system(size: 10.5, weight: .bold)).foregroundStyle(.secondary)
            ForEach(waiting.agents.prefix(limit)) { agent in
                HStack(alignment: .top, spacing: 8) {
                    Text(agent.reason == .needsApproval ? S.badgeBlocked : S.badgeYourTurn)
                        .font(.system(size: 9.5, weight: .bold))
                        .padding(.horizontal, 5).padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 4)
                            .fill((agent.reason == .needsApproval ? Color.orange : Color.blue).opacity(0.18)))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Claude Code · \(agent.project)").font(.callout.weight(.medium)).lineLimit(1)
                        if !agent.lastMessage.isEmpty {
                            Text(agent.lastMessage).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    Spacer()
                    Text(agent.since, style: .relative).font(.caption2).foregroundStyle(.tertiary)
                }
            }
            ForEach(waiting.openTasks.prefix(max(0, limit - waiting.agents.count))) { task in
                HStack(spacing: 8) {
                    Button { waiting.toggle(task.id) } label: { Image(systemName: "circle") }.buttonStyle(.borderless)
                    Text(task.text).font(.callout).lineLimit(1)
                    Spacer()
                }
            }
        }
    }
}

// MARK: - Note

@MainActor
final class NoteController: NSObject, NSWindowDelegate {
    private var panel: KeyPanel?
    private let tracker: Tracker

    init(tracker: Tracker) {
        self.tracker = tracker
    }

    func toggle() {
        panel == nil ? show() : close()
    }

    func show() {
        close()
        let size = CGSize(width: 480, height: 190)
        let p = KeyPanel(size: size)
        p.delegate = self
        let view = NoteCard(thread: tracker.current, save: { [weak self] text in
            self?.tracker.leaveNote(text)
            self?.close()
        }, cancel: { [weak self] in self?.close() })
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(origin: .zero, size: size)
        p.contentView = host
        let vf = NSScreen.underMouse.visibleFrame
        p.setFrameOrigin(CGPoint(x: vf.midX - size.width / 2, y: vf.maxY - size.height - vf.height * 0.15))
        p.makeKeyAndOrderFront(nil)
        panel = p
    }

    func close() {
        panel?.delegate = nil
        panel?.orderOut(nil)
        panel = nil
    }

    nonisolated func windowDidResignKey(_ notification: Notification) {
        MainActor.assumeIsolated { close() }
    }
}

struct NoteCard: View {
    let thread: WorkThread
    let save: (String) -> Void
    let cancel: () -> Void
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(S.beforeYouStop.uppercased()).font(.system(size: 10.5, weight: .bold)).foregroundStyle(.secondary)
            if thread.duration >= 60 {
                Text(S.noteFor(thread.title)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            TextField(S.notePlaceholder, text: $text, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 16))
                .lineLimit(1...4)
                .focused($focused)
                .onSubmit { save(text) }
            HStack {
                Text(S.noteHint).font(.caption).foregroundStyle(.tertiary)
                Spacer()
                Button(S.cancel, action: cancel).keyboardShortcut(.cancelAction)
                Button(S.save) { save(text) }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .frame(width: 440)
        .hudBackground(cornerRadius: 16)
        .padding(20)
        .onAppear { text = thread.note ?? ""; focused = true }
    }
}

// MARK: - Menu bar panel

struct MenuPanelView: View {
    @ObservedObject var tracker: Tracker
    @ObservedObject var waiting: Waiting
    let showThread: (WorkThread) -> Void
    let leaveNote: () -> Void
    let daySummary: () -> Void
    let openTraces: ([Trace]) -> Void
    let settings: () -> Void
    @State private var newTask = ""
    @State private var query = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(S.nowHeader.uppercased()).font(.system(size: 10.5, weight: .bold)).foregroundStyle(.secondary)
                if tracker.paused {
                    Label(S.paused, systemImage: "pause.circle").foregroundStyle(.orange)
                } else if tracker.current.duration >= 60 {
                    Text(tracker.current.title).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                    Text(tracker.current.summary).font(.caption).foregroundStyle(.secondary)
                } else {
                    Text(S.justStarted).font(.callout).foregroundStyle(.secondary)
                }
                HStack {
                    Button { leaveNote() } label: { Label(S.leaveNote, systemImage: "square.and.pencil") }
                    Text("⌥⌘B").font(.caption).foregroundStyle(.tertiary)
                    Spacer()
                    Button(tracker.paused ? S.resume : S.pause) { tracker.setPaused(!tracker.paused) }
                }
                .buttonStyle(.borderless)
                .padding(.top, 4)
            }

            TextField(S.searchHistory, text: $query)
                .textFieldStyle(.roundedBorder)
            if !query.trimmingCharacters(in: .whitespaces).isEmpty {
                searchResults
            } else if !tracker.today.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(S.todayHeader.uppercased()).font(.system(size: 10.5, weight: .bold)).foregroundStyle(.secondary)
                        Spacer()
                        Button(S.daySummaryMenu) { daySummary() }.buttonStyle(.borderless).font(.caption)
                    }
                    ForEach(tracker.today.prefix(6)) { thread in
                        Button { showThread(thread) } label: {
                            HStack(spacing: 8) {
                                Image(systemName: thread.note != nil ? "bookmark.fill" : "clock")
                                    .foregroundStyle(.secondary).frame(width: 16)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(thread.title).lineLimit(1)
                                    Text("\(thread.start.formatted(date: .omitted, time: .shortened)) · \(Durations.short(thread.duration))")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            WaitingList(waiting: waiting)
            HStack {
                TextField(S.addTask, text: $newTask).textFieldStyle(.roundedBorder)
                    .onSubmit { waiting.add(newTask); newTask = "" }
            }

            Divider()
            HStack {
                Text("⌥⌘R " + S.whereYouLeftOff).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button { settings() } label: { Image(systemName: "gearshape") }.help(S.settingsMenu)
                Button { NSApp.terminate(nil) } label: { Image(systemName: "power") }.help(S.quit)
            }
            .buttonStyle(.borderless)
        }
        .padding(16)
        .frame(width: 360)
    }

    /// What was found in the last 7 days: the thread, then the matching pages, documents or windows.
    @ViewBuilder private var searchResults: some View {
        let hits = HistorySearch.search(tracker.threads + [tracker.current], query: query)
        if hits.isEmpty {
            Text(S.searchNothing).font(.callout).foregroundStyle(.secondary)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(hits) { hit in
                        VStack(alignment: .leading, spacing: 3) {
                            Button { showThread(hit.thread) } label: {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(hit.thread.title).fontWeight(.semibold).lineLimit(1)
                                    Text(hit.thread.start.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(.secondary)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            ForEach(hit.traces.prefix(3)) { trace in
                                Button { openTraces([trace]) } label: {
                                    Label(trace.label, systemImage: trace.kind == .web ? "globe" : trace.kind == .document ? "doc" : "macwindow")
                                        .lineLimit(1).font(.callout)
                                }
                                .buttonStyle(.borderless)
                                .help(S.reopen(trace.appName))
                            }
                        }
                    }
                }
            }
            .frame(maxHeight: 260)
        }
    }
}
