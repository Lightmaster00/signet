import Foundation

/// A coding agent session waiting on you.
struct WaitingAgent: Identifiable, Equatable {
    enum Reason: Equatable { case yourTurn, needsApproval }

    let id: String
    let project: String
    let directory: String
    let reason: Reason
    let since: Date
    let lastMessage: String
}

enum AgentScan {
    /// Reads the end of a Claude Code transcript and tells whether the session waits on you.
    /// - yourTurn: Claude's last reply ended its turn.
    /// - needsApproval: Claude asked to use a tool and nothing happened for a minute (likely a permission prompt).
    static func classify(tail: String, modified: Date, now: Date) -> (WaitingAgent.Reason, String, String)? {
        var last: [String: Any]?
        var cwd = ""
        for line in tail.split(separator: "\n").reversed() {
            guard let data = line.data(using: .utf8),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let type = json["type"] as? String, type == "assistant" || type == "user" else { continue }
            if cwd.isEmpty { cwd = json["cwd"] as? String ?? "" }
            if last == nil { last = json }
            if !cwd.isEmpty && last != nil { break }
        }
        guard let last, last["type"] as? String == "assistant",
              let message = last["message"] as? [String: Any] else { return nil }
        let content = message["content"] as? [[String: Any]] ?? []
        let text = content.compactMap { $0["type"] as? String == "text" ? $0["text"] as? String : nil }.joined(separator: " ")
        let usesTool = content.contains { $0["type"] as? String == "tool_use" }
        let stop = message["stop_reason"] as? String
        if usesTool || stop == "tool_use" {
            return now.timeIntervalSince(modified) > 60 ? (.needsApproval, cwd, text) : nil
        }
        if stop == "end_turn" || stop == nil {
            return (.yourTurn, cwd, text)
        }
        return nil
    }

    /// Claude Code sessions touched in the last hours that are waiting on you.
    static func scan(within hours: Double = 4, now: Date = Date()) -> [WaitingAgent] {
        let root = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/projects")
        guard let walker = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.contentModificationDateKey]) else { return [] }
        let horizon = now.addingTimeInterval(-hours * 3600)
        var result: [WaitingAgent] = []
        for case let url as URL in walker where url.pathExtension == "jsonl" {
            guard let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate,
                  modified >= horizon, let handle = try? FileHandle(forReadingFrom: url) else { continue }
            defer { try? handle.close() }
            let size = (try? handle.seekToEnd()) ?? 0
            try? handle.seek(toOffset: size > 65_536 ? size - 65_536 : 0)
            guard let data = try? handle.readToEnd() else { continue }
            let tail = String(decoding: data, as: UTF8.self)
            guard let (reason, cwd, text) = classify(tail: tail, modified: modified, now: now) else { continue }
            let directory = cwd.isEmpty ? url.deletingLastPathComponent().lastPathComponent : cwd
            result.append(WaitingAgent(id: url.path, project: (directory as NSString).lastPathComponent, directory: directory,
                                       reason: reason, since: modified,
                                       lastMessage: String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(160))))
        }
        // One entry per project: the most recent session.
        var best: [String: WaitingAgent] = [:]
        for a in result where (best[a.directory]?.since ?? .distantPast) < a.since { best[a.directory] = a }
        return best.values.sorted { $0.since > $1.since }
    }
}
