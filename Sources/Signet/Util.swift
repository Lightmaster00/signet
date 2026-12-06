import AppKit
import ServiceManagement
import SwiftUI

extension NSScreen {
    static var underMouse: NSScreen {
        let p = NSEvent.mouseLocation
        return screens.first { NSMouseInRect(p, $0.frame, false) } ?? main ?? screens[0]
    }
}

/// Panel that never takes the focus (cards, progress).
final class FloatingPanel: NSPanel {
    init(size: CGSize) {
        super.init(contentRect: CGRect(origin: .zero, size: size),
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered,
                   defer: false)
        isFloatingPanel = true
        level = .statusBar
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not implemented") }

    override var canBecomeKey: Bool { false }
}

/// NSHostingView that accepts the first click even when the app isn't active.
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

struct HUDBackground: ViewModifier {
    var cornerRadius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(shape.fill(.regularMaterial))
            .overlay(shape.strokeBorder(Color.primary.opacity(0.12), lineWidth: 1))
            .clipShape(shape)
            .shadow(color: .black.opacity(0.25), radius: 14, y: 6)
    }
}

extension View {
    func hudBackground(cornerRadius: CGFloat = 16) -> some View {
        modifier(HUDBackground(cornerRadius: cornerRadius))
    }
}

enum LoginItem {
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    static func set(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("Signet: launch at login could not be changed: \(error)")
        }
    }
}

@MainActor
func showError(_ title: String, _ error: Error) {
    NSLog("Signet: \(title): \(error)")
    let alert = NSAlert()
    alert.messageText = title
    alert.informativeText = error.localizedDescription
    NSApp.activate(ignoringOtherApps: true)
    alert.runModal()
}

/// Panel that takes the keyboard without activating Signet (note field).
final class KeyPanel: NSPanel {
    init(size: CGSize) {
        super.init(contentRect: CGRect(origin: .zero, size: size),
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered,
                   defer: false)
        isFloatingPanel = true
        level = .statusBar
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not implemented") }

    override var canBecomeKey: Bool { true }
}

enum Permissions {
    static var accessibility: Bool { AXIsProcessTrusted() }

    static func requestAccessibility() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        if !AXIsProcessTrustedWithOptions(options),
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}

/// "1 h 05", "12 min", "now".
enum Durations {
    static func short(_ seconds: TimeInterval) -> String {
        let m = Int(seconds / 60)
        if m < 1 { return S.lessThanAMinute }
        if m < 60 { return "\(m) min" }
        return String(format: "%d h %02d", m / 60, m % 60)
    }
}
