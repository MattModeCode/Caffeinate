import AppKit
import XCTest
@testable import Caffeinate

final class SessionTests: XCTestCase {
    func testDurationConversion() {
        XCTAssertEqual(DurationInput(days: "", hours: "", minutes: "1").seconds, 60)
        XCTAssertEqual(DurationInput(days: "01", hours: "02", minutes: "03").seconds, 93_780)
        XCTAssertEqual(DurationInput(days: "99", hours: "23", minutes: "59").seconds, 8_639_940)
    }

    func testInvalidDuration() {
        for (days, hours, minutes) in [
            ("", "", ""), ("00", "0", "0"), ("100", "1", "0"), ("0", "24", "1"),
            ("1", "0", "60"), ("1", "0", "001"), ("-1", "2", "0"), ("1", "+1", "0"),
            ("１", "0", "1"), ("1", " 2", "3"), ("1", "0", "5m")
        ] {
            let input = DurationInput(days: days, hours: hours, minutes: minutes)
            XCTAssertNil(input.seconds, "Accepted \(input)")
        }
    }

    @MainActor
    func testNaturalExpiry() async throws {
        let session = Session()
        defer { session.stop() }
        session.start(seconds: 1, display: false)
        XCTAssertTrue(session.isRunning)
        XCTAssertFalse(session.display)
        for _ in 0..<60 {
            if !session.isRunning { break }
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertFalse(session.isRunning)
        XCTAssertEqual(session.remaining, 0)
        XCTAssertNil(session.error)
    }

    @MainActor
    func testDuplicateStartAndImmediateRestart() async throws {
        let session = Session()
        defer { session.stop() }
        session.start(seconds: 10, display: false)
        session.start(seconds: 30, display: true)
        XCTAssertFalse(session.display)
        XCTAssertTrue((1...10).contains(session.remaining))
        session.stop()
        XCTAssertFalse(session.isRunning)
        XCTAssertEqual(session.remaining, 0)

        session.start(seconds: 20, display: true)
        // Allow the old process's termination callback to arrive after the restart.
        try await Task.sleep(for: .milliseconds(250))
        XCTAssertTrue(session.isRunning)
        XCTAssertTrue(session.display)
        XCTAssertGreaterThan(session.remaining, 10)
        XCTAssertNil(session.error)
    }

    @MainActor
    func testStopTerminatesChild() async throws {
        let session = Session()
        session.start(seconds: 15, display: true)
        let child = try XCTUnwrap(session.process)
        XCTAssertTrue(child.isRunning)
        session.stop()
        let deadline = ContinuousClock.now + .seconds(2)
        while child.isRunning && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(25))
        }
        XCTAssertFalse(child.isRunning)
    }

    @MainActor
    func testHiddenPanelReleasesContent() {
        let panel = MenuPanel(contentRect: CGRect(x: 0, y: 0, width: 40, height: 40),
                              styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        weak var content: NSView?
        autoreleasepool {
            let view = NSView()
            content = view
            panel.contentView = view
            panel.orderOut(nil)
        }
        XCTAssertNil(panel.contentView)
        XCTAssertNil(content)
    }

    func testSceneLoopsWithoutASeam() {
        var lake = Lake()
        lake.draw()
        XCTAssertEqual(lake.frame(0).pixels, lake.frame(Lake.frameCount).pixels)
        XCTAssertNotEqual(lake.frame(0).pixels, lake.frame(1).pixels)
        XCTAssertTrue(lake.frame(7).pixels.allSatisfy { UInt32(bigEndian: $0) >> 24 == 0xFF })
    }

    func testPanelFitsVisibleScreen() {
        let screen = CGRect(x: -1440, y: -240, width: 1440, height: 900)
        for x in [screen.minX, screen.maxX - 24] {
            let anchor = CGRect(x: x, y: screen.maxY, width: 24, height: 24)
            let frame = Panel.placement(in: screen, below: anchor)
            XCTAssertEqual(frame.size, CGSize(width: 360, height: 462))
            XCTAssertTrue(screen.insetBy(dx: 8, dy: 8).contains(frame))
        }
        let bottom = CGRect(x: screen.minX + 80, y: screen.minY, width: 24, height: 24)
        XCTAssertTrue(screen.insetBy(dx: 8, dy: 8).contains(Panel.placement(in: screen, below: bottom)))
        for size in [CGSize(width: 300, height: 800), CGSize(width: 800, height: 400)] {
            let small = CGRect(origin: screen.origin, size: size)
            let frame = Panel.placement(in: small, below: bottom)
            XCTAssertTrue(small.insetBy(dx: 8, dy: 8).contains(frame))
            XCTAssertFalse(frame.isEmpty)
        }
    }

    @MainActor
    func testZeroDurationAndMissingExecutable() async {
        let session = Session()
        defer { session.stop() }
        session.start(seconds: 0, display: false)
        XCTAssertFalse(session.isRunning)

        let broken = Session(executable: URL(fileURLWithPath: "/dev/null/caffeinate"))
        broken.start(seconds: 5, display: true)
        XCTAssertFalse(broken.isRunning)
        XCTAssertNotNil(broken.error)
    }
}
