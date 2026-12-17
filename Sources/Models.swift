import Foundation
import Combine

// MARK: - Configuration

struct PomodoroConfig: Codable, Equatable {
    var studyMinutes: Int
    var breakMinutes: Int
    var periods: Int

    static let studyOptions = [20, 15, 30, 45, 60]
    static let breakOptions = [5, 10, 15, 20, 25]
    static let periodOptions = [2, 4, 6, 8, 10]

    static let standard = PomodoroConfig(studyMinutes: 20, breakMinutes: 5, periods: 4)
    static let storageKey = "pomodoro.config.v1"

    var totalMinutes: Int {
        studyMinutes * periods + breakMinutes * max(0, periods - 1)
    }

    var summaryText: String {
        let total = totalMinutes
        let duration: String
        if total >= 60 {
            let h = total / 60
            let m = total % 60
            duration = m == 0 ? "\(h) 小时" : "\(h) 小时 \(m) 分"
        } else {
            duration = "\(total) 分钟"
        }
        if periods <= 1 {
            return "1 个学习时段 · 约 \(duration)"
        }
        return "\(periods) 个学习时段 · \(periods - 1) 次休息 · 约 \(duration)"
    }

    static func load() -> PomodoroConfig {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let value = try? JSONDecoder().decode(PomodoroConfig.self, from: data),
              value.studyMinutes > 0,
              value.breakMinutes > 0,
              value.periods > 0 else {
            return .standard
        }
        return value
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}

// MARK: - State

enum PomodoroPhase: Equatable {
    case study
    case rest
    case finished
}

enum RunState: Equatable {
    case idle
    case running
    case paused
    case flashing
    case completed
}

// MARK: - Timer model

@MainActor
final class PomodoroModel: ObservableObject {
    @Published private(set) var config: PomodoroConfig
    @Published private(set) var phase: PomodoroPhase = .study
    @Published private(set) var roundIndex: Int = 0
    @Published private(set) var runState: RunState = .idle
    @Published private(set) var remaining: TimeInterval = 0
    @Published private(set) var segmentDuration: TimeInterval = 0
    @Published private(set) var flashOn: Bool = false

    /// Real seconds represented by one displayed minute. Normally 60.
    /// The environment variable is only a development aid for fast UI tests.
    private let timeUnit: Double
    private let logPath: String?

    private var endDate: Date?
    private var ticker: Task<Void, Never>?
    private var flashTask: Task<Void, Never>?

    init(config: PomodoroConfig? = nil, timeUnit: Double? = nil) {
        self.config = config ?? .load()
        let env = ProcessInfo.processInfo.environment["PARAIBA_POMODORO_MINUTE_SECONDS"]
            .flatMap(Double.init)
        self.timeUnit = max(0.01, timeUnit ?? env ?? 60)
        self.logPath = ProcessInfo.processInfo.environment["PARAIBA_POMODORO_LOG"]
    }

    // MARK: Read-only helpers

    var isActive: Bool {
        runState != .idle
    }

    var isPaused: Bool {
        runState == .paused
    }

    var isCompleted: Bool {
        runState == .completed
    }

    var currentSlotNumber: Int {
        min(roundIndex + 1, config.periods)
    }

    var timeString: String {
        let total = max(0, Int(ceil(remaining)))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    /// 0...1 progress of a study slot. Completed slots stay at 1.
    func fraction(for index: Int) -> Double {
        guard index >= 0, index < config.periods else { return 0 }
        if runState == .idle { return 0 }
        if runState == .completed || phase == .finished { return 1 }
        if index < roundIndex { return 1 }
        if index > roundIndex { return 0 }
        if phase == .rest { return 1 }
        guard segmentDuration > 0 else { return 0 }
        let elapsed = 1 - remaining / segmentDuration
        return min(1, max(0, elapsed))
    }

    // MARK: Commands

    func start(config newConfig: PomodoroConfig) {
        ticker?.cancel()
        ticker = nil
        flashTask?.cancel()
        flashTask = nil

        config = newConfig
        newConfig.save()

        roundIndex = 0
        phase = .study
        flashOn = false
        runState = .running
        log("START config=\(newConfig.studyMinutes)/\(newConfig.breakMinutes)/\(newConfig.periods) unit=\(timeUnit)")
        startSegment(.study)
    }

    func restartSameConfig() {
        guard runState == .completed else { return }
        start(config: config)
    }

    func togglePause() {
        switch runState {
        case .running:
            if let endDate {
                remaining = max(0, endDate.timeIntervalSinceNow)
            }
            self.endDate = nil
            runState = .paused
            log("PAUSE remaining=\(String(format: "%.2f", remaining))")
        case .paused:
            remaining = max(0.01, remaining)
            endDate = Date().addingTimeInterval(remaining)
            runState = .running
            ensureTicker()
            log("RESUME remaining=\(String(format: "%.2f", remaining))")
        default:
            break
        }
    }

    func shutdown() {
        ticker?.cancel()
        ticker = nil
        flashTask?.cancel()
        flashTask = nil
    }

    // MARK: Segment lifecycle

    private func startSegment(_ newPhase: PomodoroPhase) {
        phase = newPhase
        let minutes = newPhase == .rest ? config.breakMinutes : config.studyMinutes
        let duration = max(0.05, Double(minutes) * timeUnit)
        segmentDuration = duration
        remaining = duration
        endDate = Date().addingTimeInterval(duration)
        flashOn = false
        runState = .running
        ensureTicker()
        log("SEGMENT \(newPhase == .rest ? "rest" : "study") round=\(roundIndex + 1)/\(config.periods) seconds=\(String(format: "%.2f", duration))")
    }

    private func ensureTicker() {
        guard ticker == nil else { return }
        ticker = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: 100_000_000)
                } catch {
                    return
                }
                if Task.isCancelled { return }
                self?.tick()
            }
        }
    }

    private func stopTicker() {
        ticker?.cancel()
        ticker = nil
    }

    private func tick() {
        guard runState == .running, let endDate else { return }
        let left = endDate.timeIntervalSinceNow
        if left <= 0 {
            remaining = 0
            self.endDate = nil
            beginFlashTransition()
        } else {
            remaining = left
        }
    }

    private func beginFlashTransition() {
        guard runState == .running else { return }
        runState = .flashing
        flashOn = false
        log("PHASE_END phase=\(phase == .rest ? "rest" : "study") round=\(roundIndex + 1)/\(config.periods)")

        flashTask?.cancel()
        flashTask = Task { @MainActor [weak self] in
            guard let self else { return }
            for i in 1...3 {
                if Task.isCancelled { return }
                self.flashOn = true
                self.log("FLASH_ON \(i)/3")
                do {
                    try await Task.sleep(nanoseconds: 260_000_000)
                } catch {
                    return
                }
                if Task.isCancelled { return }
                self.flashOn = false
                self.log("FLASH_OFF \(i)/3")
                do {
                    try await Task.sleep(nanoseconds: 180_000_000)
                } catch {
                    return
                }
            }
            if Task.isCancelled { return }
            self.advanceAfterFlash()
        }
    }

    private func advanceAfterFlash() {
        flashOn = false
        switch phase {
        case .study:
            if roundIndex >= config.periods - 1 {
                phase = .finished
                runState = .completed
                remaining = 0
                segmentDuration = 0
                endDate = nil
                stopTicker()
                log("COMPLETED periods=\(config.periods)")
            } else {
                startSegment(.rest)
            }
        case .rest:
            roundIndex += 1
            startSegment(.study)
        case .finished:
            break
        }
    }

    // MARK: Development log

    private func log(_ message: String) {
        guard let logPath else { return }
        let line = String(format: "[%.3f] %@\n", Date().timeIntervalSince1970, message)
        guard let data = line.data(using: .utf8) else { return }
        let url = URL(fileURLWithPath: logPath)
        if FileManager.default.fileExists(atPath: logPath),
           let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            if let end = try? handle.seekToEnd() {
                _ = end
                try? handle.write(contentsOf: data)
            }
        } else {
            try? data.write(to: url)
        }
    }
}
