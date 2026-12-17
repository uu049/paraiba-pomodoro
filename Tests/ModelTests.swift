import Foundation

private var failures = 0

private func check(_ condition: @autoclosure () -> Bool, _ message: String) {
    if condition() {
        print("  PASS  \(message)")
    } else {
        failures += 1
        print("  FAIL  \(message)")
    }
}

@main
struct ModelTests {
    @MainActor
    static func main() async {
        print("== PomodoroModel cycle test ==")
        await cycleTest()
        print("== PomodoroModel pause test ==")
        await pauseTest()
        print(failures == 0 ? "ALL TESTS PASSED" : "\(failures) TEST(S) FAILED")
        exit(failures == 0 ? 0 : 1)
    }

    @MainActor
    private static func cycleTest() async {
        let config = PomodoroConfig(studyMinutes: 1, breakMinutes: 1, periods: 2)
        // One minute = 300 ms makes a complete two-period cycle take ~4.9 s
        // while the real flash durations (260 + 180 ms x 3) are exercised.
        let model = PomodoroModel(config: config, timeUnit: 0.3)

        var stages: [String] = []
        var flashRises = 0
        var lastFlashOn = false
        var lastSignature = ""
        var sawPartialStudy = false
        var sawRestWithFirstFull = false
        var maxFraction = 0.0

        model.start(config: config)
        check(model.runState == .running && model.phase == .study, "starts with a running study period")
        check(model.roundIndex == 0 && model.currentSlotNumber == 1, "starts at period 1")

        let deadline = Date().addingTimeInterval(9)
        while Date() < deadline {
            let signature = "\(model.runState)|\(model.phase)|\(model.roundIndex)"
            if signature != lastSignature {
                if model.runState == .running {
                    stages.append(model.phase == .study ? "学习\(model.roundIndex + 1)" : "休息\(model.roundIndex + 1)")
                } else if model.runState == .flashing {
                    stages.append("闪回")
                } else if model.runState == .completed {
                    stages.append("完成")
                }
                lastSignature = signature
            }
            if model.flashOn && !lastFlashOn { flashRises += 1 }
            lastFlashOn = model.flashOn

            if model.phase == .study, model.runState == .running {
                let f = model.fraction(for: model.roundIndex)
                maxFraction = max(maxFraction, f)
                if f > 0.05 && f < 0.95 { sawPartialStudy = true }
            }
            if model.phase == .rest, model.runState == .running || model.runState == .flashing {
                if model.fraction(for: 0) >= 0.999 { sawRestWithFirstFull = true }
                if model.fraction(for: 1) == 0 { /* next period stays empty */ }
            }
            if model.runState == .completed { break }
            try? await Task.sleep(nanoseconds: 20_000_000)
        }

        check(model.runState == .completed, "reaches completed state without manual input")
        check(model.phase == .finished, "ends with finished phase")
        check(model.roundIndex == 1, "ends after the configured number of study periods")
        check(sawPartialStudy, "study progress fills gradually (max seen: \(String(format: "%.2f", maxFraction)))")
        check(sawRestWithFirstFull, "completed study segment is filled during the break")
        check(model.fraction(for: 0) == 1 && model.fraction(for: 1) == 1, "all energy segments are full at completion")
        check(flashRises == 9, "three flashes occur at each of the three boundaries (got \(flashRises))")
        check(stages == ["学习1", "闪回", "休息1", "闪回", "学习2", "闪回", "完成"],
              "order is study → flash → break → flash → study → flash → done: \(stages.joined(separator: " → "))")
        check(model.timeString == "00:00", "finished countdown reads 00:00")
        model.shutdown()
    }

    @MainActor
    private static func pauseTest() async {
        let config = PomodoroConfig(studyMinutes: 10, breakMinutes: 5, periods: 1)
        let model = PomodoroModel(config: config, timeUnit: 0.2)   // 10 min = 2 s
        model.start(config: config)
        try? await Task.sleep(nanoseconds: 280_000_000)
        let beforePause = model.remaining
        check(beforePause < 2 && beforePause > 0.5, "countdown is running before pause")

        model.togglePause()
        check(model.runState == .paused, "togglePause enters paused state")
        let pausedAt = model.remaining
        try? await Task.sleep(nanoseconds: 500_000_000)
        check(abs(model.remaining - pausedAt) < 0.001, "remaining time does not change while paused")
        check(model.runState == .paused, "still paused after waiting")

        model.togglePause()
        check(model.runState == .running, "togglePause resumes the timer")
        try? await Task.sleep(nanoseconds: 300_000_000)
        check(model.remaining < pausedAt - 0.15, "countdown continues after resume")
        model.shutdown()
    }
}
