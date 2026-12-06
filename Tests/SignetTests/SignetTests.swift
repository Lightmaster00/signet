import XCTest
@testable import Signet

final class ThreadTests: XCTestCase {
    private func trace(_ kind: Trace.Kind, _ app: String, _ title: String, url: String? = nil) -> Trace {
        Trace(kind: kind, bundleID: "id.\(app)", appName: app, title: title, url: url)
    }

    func testRecordMergesSameTrace() {
        var t = WorkThread(start: Date(), end: Date())
        t.record(trace(.web, "Safari", "Docs", url: "https://a.com/x#part"), seconds: 30, at: Date())
        t.record(trace(.web, "Safari", "Docs (updated)", url: "https://a.com/x/"), seconds: 20, at: Date())
        t.record(trace(.app, "Xcode", "Lustre"), seconds: 100, at: Date())
        XCTAssertEqual(t.traces.count, 2)
        XCTAssertEqual(t.duration, 150)
        XCTAssertEqual(t.ranked.first?.appName, "Xcode")
        XCTAssertEqual(t.traces.first { $0.kind == .web }?.title, "Docs (updated)")
    }

    func testTitlePrefersNote() {
        var t = WorkThread(start: Date(), end: Date())
        t.record(trace(.app, "Xcode", "Lustre"), seconds: 100, at: Date())
        XCTAssertEqual(t.title, "Xcode — Lustre")
        t.note = "Wire the toggles to the API\n- test on iOS 18"
        XCTAssertEqual(t.title, "Wire the toggles to the API")
    }

    func testRestoreListOneEntryPerApp() {
        var t = WorkThread(start: Date(), end: Date())
        let now = Date()
        t.record(trace(.app, "Xcode", "A"), seconds: 60, at: now.addingTimeInterval(-30))
        t.record(trace(.app, "Xcode", "B"), seconds: 60, at: now.addingTimeInterval(-20))
        t.record(trace(.web, "Safari", "P", url: "https://p.com"), seconds: 60, at: now.addingTimeInterval(-10))
        t.record(trace(.app, "Notes", "tiny"), seconds: 3, at: now)
        let list = t.toRestore()
        XCTAssertEqual(list.map(\.label), ["P", "B"])
    }

    func testTaskExtraction() {
        let note = "Where I was\n- fix the crash\n[ ] call Sam\nTODO: ship it\n-   \nplain line"
        XCTAssertEqual(TaskItem.extract(from: note), ["fix the crash", "call Sam", "ship it"])
    }
}

final class PresenceTests: XCTestCase {
    func testAwayThenBack() {
        var clock = PresenceClock()
        let t0 = Date()
        XCTAssertNil(clock.update(idle: 10, now: t0, threshold: 300))
        XCTAssertNil(clock.update(idle: 400, now: t0.addingTimeInterval(400), threshold: 300))
        let away = clock.update(idle: 1, now: t0.addingTimeInterval(700), threshold: 300)
        XCTAssertEqual(away!, 700, accuracy: 0.5)
        XCTAssertNil(clock.update(idle: 1, now: t0.addingTimeInterval(710), threshold: 300))
    }
}

final class AgentTests: XCTestCase {
    func testYourTurnAndBlocked() {
        let done = #"{"type":"assistant","cwd":"/x/proj","message":{"stop_reason":"end_turn","content":[{"type":"text","text":"All done."}]}}"#
        let r = AgentScan.classify(tail: "garbage\n" + done, modified: Date(), now: Date())
        XCTAssertEqual(r?.0, .yourTurn)
        XCTAssertEqual(r?.1, "/x/proj")
        XCTAssertEqual(r?.2, "All done.")

        let tool = #"{"type":"assistant","cwd":"/x/proj","message":{"stop_reason":"tool_use","content":[{"type":"tool_use","name":"Bash"}]}}"#
        XCTAssertNil(AgentScan.classify(tail: tool, modified: Date(), now: Date()))
        XCTAssertEqual(AgentScan.classify(tail: tool, modified: Date(), now: Date().addingTimeInterval(120))?.0, .needsApproval)

        let user = #"{"type":"user","cwd":"/x/proj","message":{"content":"go"}}"#
        XCTAssertNil(AgentScan.classify(tail: done + "\n" + user, modified: Date(), now: Date()))
    }
}

@MainActor
final class UpdaterTests: XCTestCase {
    func testVersionComparison() {
        XCTAssertTrue(Updater.isNewer("1.0.1", than: "1.0.0"))
    }
}
