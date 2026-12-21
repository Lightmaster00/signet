import XCTest
@testable import Signet

final class RecallTests: XCTestCase {
    private func thread(_ start: Date, minutes: Double, _ traces: [(String, String, String?, Trace.Kind)], note: String? = nil) -> WorkThread {
        var t = WorkThread(start: start, end: start.addingTimeInterval(minutes * 60))
        let each = minutes * 60 / Double(max(1, traces.count))
        for (app, title, url, kind) in traces {
            t.record(Trace(kind: kind, bundleID: "id." + app, appName: app, title: title, url: url), seconds: each, at: t.end)
        }
        t.note = note
        return t
    }

    func testFindsPagesDocumentsAndNotesWithoutCaringForAccents() {
        let now = Date()
        let a = thread(now.addingTimeInterval(-7200), minutes: 30, [("Safari", "Facture électricité – EDF", "https://edf.fr/facture", .web), ("Xcode", "Model.swift", nil, .app)])
        let b = thread(now.addingTimeInterval(-3600), minutes: 20, [("Pages", "Devis client", "file:///Users/x/Devis.pages", .document)], note: "Relancer la banque")
        XCTAssertEqual(HistorySearch.search([a, b], query: "electricite").map(\.thread.id), [a.id])
        XCTAssertEqual(HistorySearch.search([a, b], query: "electricite").first?.traces.map(\.appName), ["Safari"])
        XCTAssertEqual(HistorySearch.search([a, b], query: "edf.fr facture").count, 1)
        XCTAssertEqual(HistorySearch.search([a, b], query: "banque").first?.traces, [])
        XCTAssertEqual(HistorySearch.search([a, b], query: "devis").first?.thread.id, b.id)
        XCTAssertTrue(HistorySearch.search([a, b], query: "   ").isEmpty)
        XCTAssertTrue(HistorySearch.search([a, b], query: "xcode banque").isEmpty, "every word in one place")
    }

    func testDaySummaryCountsOnlyThatDay() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Paris")!
        let day = cal.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!
        let morning = thread(cal.date(bySettingHour: 9, minute: 0, second: 0, of: day)!, minutes: 90, [("Xcode", "Relay", nil, .app)])
        let afternoon = thread(cal.date(bySettingHour: 14, minute: 0, second: 0, of: day)!, minutes: 60, [("Safari", "Docs", "https://a", .web), ("Xcode", "Relay", nil, .app)])
        let tiny = thread(cal.date(bySettingHour: 16, minute: 0, second: 0, of: day)!, minutes: 0.5, [("Mail", "x", nil, .app)])
        let yesterday = thread(cal.date(byAdding: .day, value: -1, to: morning.start)!, minutes: 120, [("Xcode", "Old", nil, .app)])
        let s = DaySummary.make([afternoon, yesterday, morning, tiny], day: day, calendar: cal)
        XCTAssertEqual(s.total, 150 * 60, accuracy: 1)
        XCTAssertEqual(s.threads.map(\.seconds), [5400, 3600])
        XCTAssertEqual(s.apps.first?.name, "Xcode")
        XCTAssertEqual(s.apps.first?.seconds ?? 0, 120 * 60, accuracy: 1)
        XCTAssertTrue(s.text.contains("- "), s.text)
        XCTAssertEqual(s.text.split(separator: "\n").filter { $0.hasPrefix("- ") }.count, 2)
    }
}
