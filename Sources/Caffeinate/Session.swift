import Foundation
import Combine

struct DurationInput: Equatable {
    var days = "00"
    var hours = "01"
    var minutes = "00"

    static func component(_ text: String, limit: Int) -> Int? {
        if text.isEmpty { return 0 }
        guard text.utf8.count <= 2, text.utf8.allSatisfy({ (48...57).contains($0) }),
              let value = Int(text), value <= limit else { return nil }
        return value
    }

    var seconds: Int? {
        guard let d = Self.component(days, limit: 99),
              let h = Self.component(hours, limit: 23),
              let m = Self.component(minutes, limit: 59) else { return nil }
        let total = ((d * 24 + h) * 60 + m) * 60
        return total > 0 ? total : nil
    }
}

@MainActor
final class Session: ObservableObject {
    @Published private(set) var isRunning = false
    @Published private(set) var remaining = 0
    @Published private(set) var error: String?
    private(set) var display = false
    private(set) var total = 0
    private(set) var process: Process?
    private var timer: Timer?
    private let executable: URL

    init(executable: URL = URL(fileURLWithPath: "/usr/bin/caffeinate")) {
        self.executable = executable
    }

    func start(seconds: Int, display: Bool) {
        guard process == nil, (1...8_639_940).contains(seconds) else { return }
        let child = Process()
        child.executableURL = executable
        child.arguments = (display ? ["-i", "-d"] : ["-i"]) +
            ["-t", String(seconds), "-w", String(ProcessInfo.processInfo.processIdentifier)]
        child.terminationHandler = { [weak self] finished in
            Task { @MainActor in
                guard let self, self.process === finished else { return }
                if finished.terminationStatus != 0 || finished.terminationReason != .exit {
                    self.error = "Sleep prevention stopped unexpectedly."
                }
                self.clear()
            }
        }
        do {
            try child.run()
        } catch {
            self.error = "Couldn’t start caffeinate. Try again."
            return
        }
        self.error = nil
        self.display = display
        process = child
        total = seconds
        remaining = seconds
        isRunning = true

        // Recompute from a continuous deadline so missed ticks never extend the session.
        let deadline = ContinuousClock.now + .seconds(seconds)
        let ticker = Timer(timeInterval: 1, repeats: true) { [weak self] tick in
            MainActor.assumeIsolated {
                guard let self, self.timer === tick else { return }
                let left = ContinuousClock.now.duration(to: deadline).components
                self.remaining = max(0, Int(left.seconds) + (left.attoseconds > 0 ? 1 : 0))
                if self.remaining == 0 { self.stop() }
            }
        }
        ticker.fireDate = Date(timeIntervalSinceNow: 1)
        timer = ticker
        RunLoop.main.add(ticker, forMode: .common)
    }

    func stop() {
        let child = process
        clear()
        if let child, child.isRunning { child.terminate() }
    }

    private func clear() {
        timer?.invalidate()
        timer = nil
        process = nil
        remaining = 0
        isRunning = false
    }
}
