import XCTest
@testable import EmbersteadCore

final class MusicTests: XCTestCase {
    func testTracksLoopCleanly() {
        for t in Chiptune.Track.allCases {
            let s = Chiptune.render(t), seconds = Double(s.count) / Double(Chiptune.rate)
            XCTAssertTrue((45...70).contains(seconds), "\(t) is \(seconds) s")
            XCTAssertLessThanOrEqual(s.map(abs).max()!, 0.83); XCTAssertEqual(s.reduce(0, +) / Float(s.count), 0, accuracy: 0.001)
            // The step across the loop point is no bigger than the ones inside the music.
            var steps = zip(s, s.dropFirst()).map { abs($1 - $0) }; steps.sort()
            XCTAssertLessThan(abs(s[0] - s[s.count - 1]), steps[Int(Double(steps.count) * 0.9999)])
            XCTAssertEqual(Chiptune.wav(t).count, 44 + s.count * 2)
        }
    }
}
