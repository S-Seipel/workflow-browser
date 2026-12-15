import Dispatch
import Foundation
import XCTest
@testable import WorkflowsCore

final class CoalescedWorkTests: XCTestCase {
    func testContinuousChangesKeepFirstDeadlineAndConsumeLatestState() async {
        await MainActor.run {
            // Persistence and resource trimming use different delays but must
            // both make progress while a page updates its title continuously.
            for delay in [0.4, 0.8] {
                var now: TimeInterval = 0
                var queued: [(deadline: TimeInterval, item: DispatchWorkItem)] = []
                let work = CoalescedWork(delay: delay) { wait, item in
                    queued.append((now + wait, item))
                }
                var latestState = 0
                var written: [Int] = []
                for update in 0..<20 {
                    now = Double(update) * 0.1
                    latestState = update
                    work.schedule { written.append(latestState) }
                }
                XCTAssertEqual(queued.count, 1)
                XCTAssertEqual(queued[0].deadline, delay)
                queued[0].item.perform()
                XCTAssertEqual(written, [19])

                now = 2
                latestState = 20
                work.schedule { written.append(latestState) }
                XCTAssertEqual(queued.count, 2)
                XCTAssertEqual(queued[1].deadline, 2 + delay)
                queued[1].item.perform()
                XCTAssertEqual(written, [19, 20])
            }
        }
    }

    func testCancellationCannotConsumeAReplacementRequest() async {
        await MainActor.run {
            var queued: [DispatchWorkItem] = []
            let work = CoalescedWork(delay: 0.4) { _, item in queued.append(item) }
            var written: [String] = []
            work.schedule { written.append("old workspace") }
            work.cancel()
            work.schedule { written.append("new workspace") }
            queued[0].perform()
            XCTAssertTrue(written.isEmpty)
            work.schedule { written.append("duplicate request") }
            XCTAssertEqual(queued.count, 2)
            queued[1].perform()
            XCTAssertEqual(written, ["new workspace"])
        }
    }

    func testAnActionCanRequestTheNextPass() async {
        await MainActor.run {
            var queued: [DispatchWorkItem] = []
            let work = CoalescedWork(delay: 0.8) { _, item in queued.append(item) }
            var passes = 0
            work.schedule {
                passes += 1
                work.schedule { passes += 1 }
            }
            queued[0].perform()
            XCTAssertEqual(passes, 1)
            XCTAssertEqual(queued.count, 2)
            queued[1].perform()
            XCTAssertEqual(passes, 2)
        }
    }
}
