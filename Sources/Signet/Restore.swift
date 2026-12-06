import AppKit

/// Brings back the apps, pages and documents of a thread.
@MainActor
enum Restorer {
    static func restore(_ traces: [Trace]) {
        let ws = NSWorkspace.shared
        // Least recent first, so the last thing you used ends up in front.
        for trace in traces.sorted(by: { $0.lastSeen < $1.lastSeen }) {
            let appURL = ws.urlForApplication(withBundleIdentifier: trace.bundleID)
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            switch trace.kind {
            case .web, .document:
                guard let string = trace.url, let url = URL(string: string) else { continue }
                if let appURL {
                    ws.open([url], withApplicationAt: appURL, configuration: config)
                } else {
                    ws.open(url)
                }
            case .app:
                if let appURL { ws.openApplication(at: appURL, configuration: config) }
            }
        }
    }

    static func icon(for trace: Trace) -> NSImage {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: trace.bundleID) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return NSImage(systemSymbolName: "app.dashed", accessibilityDescription: nil) ?? NSImage()
    }
}
