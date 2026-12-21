import AppKit
import Carbon
import Combine
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let prefs = Prefs.shared
    private var tracker: Tracker!
    private var waiting: Waiting!
    private var returnPanel: ReturnController!
    private var note: NoteController!
    private var settings: SettingsWindowController!
    private var summary: SummaryController!
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var hotKeys: [UInt32?] = []
    private var bag = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        tracker = Tracker()
        waiting = Waiting()
        returnPanel = ReturnController(tracker: tracker, waiting: waiting)
        note = NoteController(tracker: tracker)
        settings = SettingsWindowController()
        summary = SummaryController(tracker: tracker)

        tracker.onReturn = { [weak self] thread, away in
            guard let self, self.prefs.smartReturn, away >= self.prefs.awayMinutes * 60 else { return }
            // Give the desktop a moment to come back before showing the card.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self.returnPanel.show(thread, away: away) }
        }

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.autosaveName = "Signet.Main"
        statusItem.button?.image = NSImage(systemSymbolName: "bookmark", accessibilityDescription: "Signet")
        statusItem.button?.target = self
        statusItem.button?.action = #selector(togglePanel)
        popover.behavior = .transient

        tracker.$paused
            .sink { [weak self] paused in
                DispatchQueue.main.async {
                    self?.statusItem.button?.image = NSImage(systemSymbolName: paused ? "bookmark.slash" : "bookmark",
                                                             accessibilityDescription: "Signet")
                }
            }
            .store(in: &bag)

        registerHotKeys()
        prefs.$hotkeysEnabled.dropFirst()
            .sink { [weak self] _ in DispatchQueue.main.async { self?.registerHotKeys() } }
            .store(in: &bag)

        Updater.startAutomaticChecks()
        if !prefs.onboarded {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in self?.welcome() }
        }
    }

    @objc private func togglePanel() {
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        waiting.reload()
        let view = MenuPanelView(
            tracker: tracker, waiting: waiting,
            showThread: { [weak self] thread in
                self?.popover.performClose(nil)
                self?.returnPanel.show(thread, away: nil)
            },
            leaveNote: { [weak self] in self?.popover.performClose(nil); self?.note.show() },
            daySummary: { [weak self] in self?.popover.performClose(nil); self?.summary.show() },
            openTraces: { [weak self] traces in self?.popover.performClose(nil); Restorer.restore(traces) },
            settings: { [weak self] in self?.popover.performClose(nil); self?.settings.show() })
        popover.contentViewController = NSHostingController(rootView: view)
        guard let button = statusItem.button else { return }
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    private func smartReturnNow() {
        if returnPanel.isShown { returnPanel.close(); return }
        if let thread = tracker.lastThread {
            returnPanel.show(thread, away: nil)
        } else {
            NSSound.beep()
        }
    }

    private func registerHotKeys() {
        for id in hotKeys { HotKeyCenter.shared.unregister(id) }
        hotKeys = []
        guard prefs.hotkeysEnabled else { return }
        let mods = optionKey | cmdKey
        hotKeys.append(HotKeyCenter.shared.register(keyCode: kVK_ANSI_B, modifiers: mods) { [weak self] in
            self?.note.toggle()
        })
        hotKeys.append(HotKeyCenter.shared.register(keyCode: kVK_ANSI_R, modifiers: mods) { [weak self] in
            self?.smartReturnNow()
        })
    }

    private func welcome() {
        prefs.onboarded = true
        let alert = NSAlert()
        alert.messageText = S.welcomeTitle
        alert.informativeText = S.welcomeText
        alert.icon = NSApp.applicationIconImage
        alert.addButton(withTitle: Permissions.accessibility ? S.ok : S.allowAccessibility)
        if !Permissions.accessibility { alert.addButton(withTitle: S.notNow) }
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn && !Permissions.accessibility {
            Permissions.requestAccessibility()
        }
    }
}

// MARK: - Settings

@MainActor
final class SettingsWindowController {
    private var window: NSWindow?

    func show() {
        if window == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView()))
            w.title = S.settingsTitle
            w.styleMask = [.titled, .closable, .miniaturizable]
            w.isReleasedWhenClosed = false
            w.center()
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

@MainActor
struct SettingsView: View {
    @ObservedObject private var prefs = Prefs.shared
    @State private var launchAtLogin = LoginItem.isEnabled
    @State private var accessibility = Permissions.accessibility
    private let poll = Timer.publish(every: 1.5, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section {
                Toggle(S.launchAtLogin, isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in LoginItem.set(on) }
                Toggle(S.smartReturnToggle, isOn: $prefs.smartReturn)
                LabeledContent(S.awayAfter(Int(prefs.awayMinutes))) {
                    Slider(value: $prefs.awayMinutes, in: 2...30, step: 1).frame(width: 200)
                }
                Toggle(S.followTabs, isOn: $prefs.followBrowserTabs)
                Toggle(S.showAgents, isOn: $prefs.showAgents)
            }
            Section(S.daySummaryMenu) {
                Toggle(S.daySummaryToggle, isOn: $prefs.daySummary)
                if prefs.daySummary {
                    DatePicker(S.daySummaryAt, selection: Binding(
                        get: { Calendar.current.startOfDay(for: Date()).addingTimeInterval(Double(prefs.daySummaryMinute) * 60) },
                        set: { d in
                            let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                            prefs.daySummaryMinute = (c.hour ?? 18) * 60 + (c.minute ?? 0)
                        }), displayedComponents: .hourAndMinute)
                }
            }
            Section(S.shortcutsHeader) {
                Toggle(S.shortcutsEnable, isOn: $prefs.hotkeysEnabled)
                LabeledContent(S.leaveNote) { Text("⌥⌘B").monospaced() }
                LabeledContent(S.whereYouLeftOff) { Text("⌥⌘R").monospaced() }
            }
            Section(S.privacyHeader) {
                Text(S.privacyText).font(.callout).foregroundStyle(.secondary)
                ForEach(prefs.excludedApps, id: \.self) { id in
                    HStack {
                        Text(NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)?
                            .deletingPathExtension().lastPathComponent ?? id)
                        Spacer()
                        Button { prefs.excludedApps.removeAll { $0 == id } } label: { Image(systemName: "minus.circle") }
                            .buttonStyle(.borderless)
                    }
                }
                Button(S.excludeApp) { chooseApp() }
                Button(S.forgetHistory, role: .destructive) { forgetHistory() }
            }
            Section(S.permissionsHeader) {
                HStack {
                    VStack(alignment: .leading) {
                        Text(S.accessibility)
                        Text(S.accessibilityHelp).font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if accessibility {
                        Label(S.granted, systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button(S.allowAccessibility) { Permissions.requestAccessibility() }
                    }
                }
            }
            Section {
                HStack {
                    Text(S.version(Updater.currentVersion)).foregroundStyle(.secondary)
                    Spacer()
                    if Updater.isConfigured {
                        Toggle(S.autoUpdates, isOn: $prefs.autoCheckUpdates).toggleStyle(.checkbox)
                        Button(S.checkUpdates) { Updater.checkNow() }
                    }
                }
                Link(S.sourceCode, destination: URL(string: "https://github.com/Lightmaster00/signet")!)
            }
        }
        .formStyle(.grouped)
        .frame(width: 540, height: 600)
        .onReceive(poll) { _ in accessibility = Permissions.accessibility }
    }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK, let url = panel.url, let id = Bundle(url: url)?.bundleIdentifier,
              !prefs.excludedApps.contains(id) else { return }
        prefs.excludedApps.append(id)
    }

    private func forgetHistory() {
        let alert = NSAlert()
        alert.messageText = S.forgetHistoryConfirm
        alert.addButton(withTitle: S.forgetHistory)
        alert.addButton(withTitle: S.cancel)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        NotificationCenter.default.post(name: .signetForget, object: nil)
    }
}
