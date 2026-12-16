import XCTest
@testable import PadDockCore

final class TelemetryTests: XCTestCase {
    func testDeltas() {
        let a = ProcessReading(time: 1, seconds: 2, footprint: nil, headroom: nil)
        let b = ProcessReading(time: 3, seconds: 6, footprint: 1048576, headroom: nil)
        XCTAssertEqual(b.percent(since: a, cores: 4), 50)
        XCTAssertNil(a.percent(since: b, cores: 4))
        let t = Traffic(requests: 0, inferences: 0, connections: nil, received: nil, sent: nil)
        let first = Observation(a, t, thermal: "Fair", after: nil)
        XCTAssertNil(first.cpu)
        let next = Observation(b, Traffic(requests: 4, inferences: 1, connections: 1, received: 20, sent: 40), thermal: "Fair", after: first)
        XCTAssertEqual(next.requests, 2)
        XCTAssertEqual(next.inferences, 0.5)
        XCTAssertNil(next.upload)
        XCTAssertEqual(next.memory, 1)
    }

    func testSampler() {
        var history = History()
        let t = Traffic(requests: 0, inferences: 0, connections: 0, received: 0, sent: 0)
        let start = ProcessInfo.processInfo.systemUptime
        for _ in 0..<10000 {
            history.append(Observation(.read(), t, thermal: "Nominal", after: history.values.last))
        }
        print("Sampler microseconds per observation", (ProcessInfo.processInfo.systemUptime - start) * 100)
        XCTAssertTrue((1801...1920).contains(history.values.count))
        XCTAssertNotNil(history.peak)
    }
}
