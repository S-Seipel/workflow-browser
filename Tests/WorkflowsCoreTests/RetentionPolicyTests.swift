import Foundation
import XCTest
@testable import WorkflowsCore

final class RetentionPolicyTests: XCTestCase {
    private let date = Date(timeIntervalSince1970: 1_700_000_000)

    private func candidates(_ count: Int) -> [RetentionCandidate] {
        (0..<count).map { index in
            RetentionCandidate(lastUsedAt: date.addingTimeInterval(Double(index)))
        }
    }

    func testGlobalNormalBudgetKeepsActiveAndThreeMostRecentInactiveTabs() {
        let tabs = candidates(6)
        let evicted = RetentionPolicy.evictions(
            candidates: tabs, activeTabID: tabs[0].id,
            retainedLimit: 3, pressure: .normal
        )
        XCTAssertEqual(evicted, [tabs[1].id, tabs[2].id])
        XCTAssertFalse(evicted.contains(tabs[0].id))
    }

    func testMemoryPressureShrinksInactiveBudget() {
        let tabs = candidates(4)
        XCTAssertEqual(
            RetentionPolicy.evictions(candidates: tabs, activeTabID: tabs[3].id, retainedLimit: 3, pressure: .warning),
            [tabs[0].id, tabs[1].id]
        )
        XCTAssertEqual(
            RetentionPolicy.evictions(candidates: tabs, activeTabID: tabs[3].id, retainedLimit: 3, pressure: .critical),
            [tabs[0].id, tabs[1].id, tabs[2].id]
        )
    }

    func testProtectedBusyAndKeepAliveTabsSurviveCriticalPressure() {
        var tabs = candidates(5)
        tabs[0].isProtected = true
        tabs[1].keepAlive = true
        tabs[2].isBusy = true
        XCTAssertEqual(
            RetentionPolicy.evictions(candidates: tabs, activeTabID: tabs[3].id, retainedLimit: 0, pressure: .critical),
            [tabs[4].id]
        )
    }

    func testDuplicateCandidateCannotBypassAnExemptionOrBeEvictedTwice() {
        var tabs = candidates(3)
        var protectedCopy = tabs[0]
        protectedCopy.isProtected = true
        tabs.append(protectedCopy)
        tabs.append(tabs[1])
        let evicted = RetentionPolicy.evictions(candidates: tabs, activeTabID: nil, retainedLimit: 0, pressure: .normal)
        XCTAssertEqual(evicted, [tabs[1].id, tabs[2].id])
    }

    func testTiesAreDeterministicAndNegativeBudgetDoesNotCrash() throws {
        let first = try XCTUnwrap(UUID(uuidString: "00000000-0000-0000-0000-000000000001"))
        let second = try XCTUnwrap(UUID(uuidString: "00000000-0000-0000-0000-000000000002"))
        let tabs = [RetentionCandidate(id: second, lastUsedAt: date), RetentionCandidate(id: first, lastUsedAt: date)]
        XCTAssertEqual(
            RetentionPolicy.evictions(candidates: tabs, activeTabID: nil, retainedLimit: -1, pressure: .normal),
            [first, second]
        )
        XCTAssertTrue(RetentionPolicy.evictions(candidates: [], activeTabID: nil, retainedLimit: 3, pressure: .normal).isEmpty)
    }

    func testWarningDoesNotIncreaseAnAlreadySmallerBudget() {
        let tabs = candidates(2)
        XCTAssertEqual(
            RetentionPolicy.evictions(candidates: tabs, activeTabID: nil, retainedLimit: 0, pressure: .warning),
            tabs.map(\.id)
        )
    }
}
