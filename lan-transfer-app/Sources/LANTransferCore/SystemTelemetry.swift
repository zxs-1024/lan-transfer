import Foundation

// MARK: - Runner & Status Bar Preferences

public enum RunnerKind: String, CaseIterable, Identifiable, Codable, Sendable {
    case rat
    case ox
    case tiger
    case rabbit
    case dragon
    case snake
    case horse
    case goat
    case monkey
    case rooster
    case dog
    case pig
    case classic
    case custom

    public var id: String { rawValue }

    public static var zodiacCases: [RunnerKind] {
        [.rat, .ox, .tiger, .rabbit, .dragon, .snake, .horse, .goat, .monkey, .rooster, .dog, .pig]
    }

    public var isZodiac: Bool {
        switch self {
        case .classic, .custom: false
        default: true
        }
    }

    public var isAnimatedBuiltIn: Bool {
        isZodiac
    }

    public static func fromStoredRawValue(_ raw: String?) -> RunnerKind {
        guard let raw, !raw.isEmpty else { return .rabbit }
        if let direct = RunnerKind(rawValue: raw) {
            return direct
        }
        switch raw {
        case "bunny", "cat", "pulse":
            return .rabbit
        default:
            return .rabbit
        }
    }

    public var localizedKey: LocalizedKey {
        switch self {
        case .rat: .runnerRat
        case .ox: .runnerOx
        case .tiger: .runnerTiger
        case .rabbit: .runnerRabbit
        case .dragon: .runnerDragon
        case .snake: .runnerSnake
        case .horse: .runnerHorse
        case .goat: .runnerGoat
        case .monkey: .runnerMonkey
        case .rooster: .runnerRooster
        case .dog: .runnerDog
        case .pig: .runnerPig
        case .classic: .runnerClassic
        case .custom: .runnerCustom
        }
    }
}

public enum RunnerPalette: String, CaseIterable, Identifiable, Codable, Sendable {
    case paperCutRed
    case monochromeTemplate

    public var id: String { rawValue }

    public var localizedKey: LocalizedKey {
        switch self {
        case .paperCutRed: .palettePaperCutRed
        case .monochromeTemplate: .paletteMonochrome
        }
    }
}

public enum RunnerSpeedMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case cpuResponsive
    case steady
    case paused

    public var id: String { rawValue }

    public var localizedKey: LocalizedKey {
        switch self {
        case .cpuResponsive: .speedCPUResponsive
        case .steady: .speedSteady
        case .paused: .speedPaused
        }
    }
}

public enum StatusBarMetricStyle: String, CaseIterable, Identifiable, Codable, Sendable {
    case none
    case cpu
    case memory
    case network

    public var id: String { rawValue }

    public var localizedKey: LocalizedKey {
        switch self {
        case .none: .metricNone
        case .cpu: .metricCPU
        case .memory: .metricMemory
        case .network: .metricNetwork
        }
    }
}

public enum RunnerCadence {
    public static let minFrameInterval: TimeInterval = 0.055
    public static let maxFrameInterval: TimeInterval = 0.38
    public static let steadyFrameInterval: TimeInterval = 0.16

    public static func frameInterval(cpuPercent: Double, mode: RunnerSpeedMode) -> TimeInterval? {
        switch mode {
        case .paused:
            return nil
        case .steady:
            return steadyFrameInterval
        case .cpuResponsive:
            let clamped = min(100.0, max(0.0, cpuPercent))
            let ratio = 1.0 - (clamped / 100.0)
            return minFrameInterval + (maxFrameInterval - minFrameInterval) * pow(ratio, 1.6)
        }
    }
}

public enum StatusBarLayout {
    public static func iconOnlyLength(maxFrameWidth: Double) -> Double {
        let safeWidth = maxFrameWidth.isFinite ? max(0, maxFrameWidth) : 24
        return max(26.0, ceil(safeWidth) + 6.0)
    }
}

// MARK: - Telemetry Models

public struct CPUTicks: Equatable, Sendable {
    public let user: UInt64
    public let system: UInt64
    public let idle: UInt64
    public let nice: UInt64

    public init(user: UInt64, system: UInt64, idle: UInt64, nice: UInt64) {
        self.user = user
        self.system = system
        self.idle = idle
        self.nice = nice
    }
}

public struct CPUMetrics: Equatable, Sendable {
    public let totalPercent: Double
    public let systemPercent: Double
    public let userPercent: Double
    public let idlePercent: Double

    public static let zero = CPUMetrics(totalPercent: 0, systemPercent: 0, userPercent: 0, idlePercent: 100)

    public init(totalPercent: Double, systemPercent: Double, userPercent: Double, idlePercent: Double) {
        self.totalPercent = totalPercent
        self.systemPercent = systemPercent
        self.userPercent = userPercent
        self.idlePercent = idlePercent
    }

    public static func compute(previous: CPUTicks, current: CPUTicks) -> CPUMetrics? {
        guard current.user >= previous.user,
              current.system >= previous.system,
              current.idle >= previous.idle,
              current.nice >= previous.nice else {
            return nil
        }

        let deltaUser = (current.user - previous.user) + (current.nice - previous.nice)
        let deltaSystem = current.system - previous.system
        let deltaIdle = current.idle - previous.idle
        let total = deltaUser + deltaSystem + deltaIdle
        guard total > 0 else { return nil }

        let totalDouble = Double(total)
        let userPercent = min(100.0, max(0.0, Double(deltaUser) / totalDouble * 100.0))
        let systemPercent = min(100.0, max(0.0, Double(deltaSystem) / totalDouble * 100.0))
        let idlePercent = min(100.0, max(0.0, Double(deltaIdle) / totalDouble * 100.0))
        let usedPercent = min(100.0, max(0.0, userPercent + systemPercent))

        return CPUMetrics(
            totalPercent: usedPercent,
            systemPercent: systemPercent,
            userPercent: userPercent,
            idlePercent: idlePercent
        )
    }
}

public struct MemoryMetrics: Equatable, Sendable {
    public let totalBytes: UInt64
    public let usedBytes: UInt64
    public let usedPercent: Double
    public let pressurePercent: Double
    public let appBytes: UInt64
    public let wiredBytes: UInt64
    public let compressedBytes: UInt64

    public static let zero = MemoryMetrics(
        totalBytes: 0,
        usedBytes: 0,
        usedPercent: 0,
        pressurePercent: 0,
        appBytes: 0,
        wiredBytes: 0,
        compressedBytes: 0
    )

    public init(
        totalBytes: UInt64,
        usedBytes: UInt64,
        usedPercent: Double,
        pressurePercent: Double,
        appBytes: UInt64,
        wiredBytes: UInt64,
        compressedBytes: UInt64
    ) {
        self.totalBytes = totalBytes
        self.usedBytes = usedBytes
        self.usedPercent = usedPercent
        self.pressurePercent = pressurePercent
        self.appBytes = appBytes
        self.wiredBytes = wiredBytes
        self.compressedBytes = compressedBytes
    }

    public static func compute(
        totalBytes: UInt64,
        pageSize: UInt64,
        activePages: UInt64,
        wiredPages: UInt64,
        compressedPages: UInt64,
        internalPages: UInt64,
        purgeablePages: UInt64,
        pressureLevel: Int32
    ) -> MemoryMetrics {
        let appPages = internalPages > purgeablePages ? (internalPages - purgeablePages) : 0
        let appMul = appPages.multipliedReportingOverflow(by: pageSize)
        let wiredMul = wiredPages.multipliedReportingOverflow(by: pageSize)
        let compMul = compressedPages.multipliedReportingOverflow(by: pageSize)
        let appBytes = appMul.overflow ? totalBytes : appMul.partialValue
        let wiredBytes = wiredMul.overflow ? totalBytes : wiredMul.partialValue
        let compressedBytes = compMul.overflow ? totalBytes : compMul.partialValue

        let sum1 = appBytes.addingReportingOverflow(wiredBytes)
        let partial1 = sum1.overflow ? totalBytes : sum1.partialValue
        let sum2 = partial1.addingReportingOverflow(compressedBytes)
        let rawUsed = sum2.overflow ? totalBytes : sum2.partialValue
        let usedBytes = min(totalBytes, rawUsed)
        let usedPercent = totalBytes > 0
            ? min(100.0, max(0.0, Double(usedBytes) / Double(totalBytes) * 100.0))
            : 0.0

        let rawPressure: Double
        if totalBytes > 0 {
            let lockedAndCompressed = Double(wiredBytes) + Double(compressedBytes)
            rawPressure = min(100.0, max(0.0, lockedAndCompressed / Double(totalBytes) * 100.0))
        } else {
            rawPressure = 0.0
        }

        let pressurePercent: Double
        switch pressureLevel {
        case 4: // DISPATCH_MEMORYPRESSURE_CRITICAL
            pressurePercent = max(85.0, rawPressure)
        case 2: // DISPATCH_MEMORYPRESSURE_WARN
            pressurePercent = max(60.0, rawPressure)
        default:
            pressurePercent = rawPressure
        }

        return MemoryMetrics(
            totalBytes: totalBytes,
            usedBytes: usedBytes,
            usedPercent: usedPercent,
            pressurePercent: min(100.0, max(0.0, pressurePercent)),
            appBytes: appBytes,
            wiredBytes: wiredBytes,
            compressedBytes: compressedBytes
        )
    }
}

public struct StorageMetrics: Equatable, Sendable {
    public let totalBytes: UInt64
    public let usedBytes: UInt64
    public let availableBytes: UInt64
    public let usedPercent: Double

    public static let zero = StorageMetrics(totalBytes: 0, usedBytes: 0, availableBytes: 0, usedPercent: 0)

    public init(totalBytes: UInt64, usedBytes: UInt64, availableBytes: UInt64, usedPercent: Double) {
        self.totalBytes = totalBytes
        self.usedBytes = usedBytes
        self.availableBytes = availableBytes
        self.usedPercent = usedPercent
    }

    public static func compute(totalBytes: Int64, availableBytes: Int64) -> StorageMetrics {
        let total = UInt64(max(0, totalBytes))
        let available = min(total, UInt64(max(0, availableBytes)))
        let used = total - available
        let usedPercent = total > 0 ? min(100.0, max(0.0, Double(used) / Double(total) * 100.0)) : 0.0
        return StorageMetrics(totalBytes: total, usedBytes: used, availableBytes: available, usedPercent: usedPercent)
    }
}

public enum BatteryPowerSource: String, Equatable, Sendable {
    case battery
    case acPower
    case charging
}

public struct BatteryMetrics: Equatable, Sendable {
    public let chargePercent: Double
    public let powerSource: BatteryPowerSource
    public let maxCapacityPercent: Double?
    public let cycleCount: Int?
    public let temperatureCelsius: Double?

    public init(
        chargePercent: Double,
        powerSource: BatteryPowerSource,
        maxCapacityPercent: Double?,
        cycleCount: Int?,
        temperatureCelsius: Double?
    ) {
        self.chargePercent = min(100.0, max(0.0, chargePercent))
        self.powerSource = powerSource
        self.maxCapacityPercent = maxCapacityPercent.map { min(100.0, max(0.0, $0)) }
        self.cycleCount = cycleCount
        self.temperatureCelsius = temperatureCelsius
    }

    public static func parseTemperatureCelsius(raw: Double) -> Double? {
        guard raw.isFinite else { return nil }
        let celsius: Double
        if raw > 20_000 && raw <= 40_000 {
            celsius = (raw / 100.0) - 273.15
        } else if raw > 500 && raw <= 10_000 {
            celsius = raw / 100.0
        } else if raw >= -20 && raw <= 100 {
            celsius = raw
        } else {
            return nil
        }
        guard celsius >= -20.0 && celsius <= 100.0 else { return nil }
        return celsius
    }

    public static func computeHealthPercent(
        rawMaxCapacity: Double?,
        maxCapacity: Double?,
        designCapacity: Double?
    ) -> Double? {
        if let design = designCapacity, design > 0 {
            if let rawMax = rawMaxCapacity, rawMax > 0 {
                return min(100.0, max(0.0, (rawMax / design) * 100.0))
            }
            if let maxCap = maxCapacity, maxCap > 100 {
                return min(100.0, max(0.0, (maxCap / design) * 100.0))
            }
        }
        if let maxCap = maxCapacity, maxCap > 0, maxCap <= 100 {
            return maxCap
        }
        return nil
    }

    /// Sandbox-safe parser for dictionaries returned by `IOPSGetPowerSourceDescription`.
    public static func fromPowerSourceDescription(_ description: [String: Any]) -> BatteryMetrics? {
        guard let type = description["Type"] as? String, type == "InternalBattery" else {
            return nil
        }
        if let isPresent = description["Is Present"] as? Bool, !isPresent {
            return nil
        }

        func numeric(_ value: Any?) -> Double? {
            if let number = value as? NSNumber {
                return number.doubleValue
            }
            if let dbl = value as? Double { return dbl }
            if let int = value as? Int { return Double(int) }
            return nil
        }

        guard let current = numeric(description["Current Capacity"]),
              let maxCap = numeric(description["Max Capacity"]),
              maxCap > 0 else {
            return nil
        }

        let chargePercent = (current / maxCap) * 100.0
        let isCharging = (description["Is Charging"] as? Bool) ?? false
        let isCharged = (description["Is Charged"] as? Bool) ?? false
        let powerState = description["Power Source State"] as? String

        let source: BatteryPowerSource
        if isCharging {
            source = .charging
        } else if powerState == "AC Power" || isCharged {
            source = .acPower
        } else {
            source = .battery
        }

        return BatteryMetrics(
            chargePercent: chargePercent,
            powerSource: source,
            maxCapacityPercent: nil,
            cycleCount: nil,
            temperatureCelsius: nil
        )
    }
}

public enum NetworkConnectionKind: String, Equatable, Sendable {
    case wifi
    case ethernet
    case other
    case disconnected
}

public struct NetworkByteCounters: Equatable, Sendable {
    public let receivedBytes: UInt64
    public let sentBytes: UInt64

    public init(receivedBytes: UInt64, sentBytes: UInt64) {
        self.receivedBytes = receivedBytes
        self.sentBytes = sentBytes
    }
}

public struct NetworkMetrics: Equatable, Sendable {
    public let connectionKind: NetworkConnectionKind
    public let interfaceName: String?
    public let localIP: String?
    public let uploadBytesPerSecond: Double
    public let downloadBytesPerSecond: Double

    public static let disconnected = NetworkMetrics(
        connectionKind: .disconnected,
        interfaceName: nil,
        localIP: nil,
        uploadBytesPerSecond: 0,
        downloadBytesPerSecond: 0
    )

    public init(
        connectionKind: NetworkConnectionKind,
        interfaceName: String?,
        localIP: String?,
        uploadBytesPerSecond: Double,
        downloadBytesPerSecond: Double
    ) {
        self.connectionKind = connectionKind
        self.interfaceName = interfaceName
        self.localIP = localIP
        self.uploadBytesPerSecond = max(0, uploadBytesPerSecond)
        self.downloadBytesPerSecond = max(0, downloadBytesPerSecond)
    }

    public static func computeSpeed(
        previous: NetworkByteCounters,
        current: NetworkByteCounters,
        elapsedSeconds: Double
    ) -> (upload: Double, download: Double) {
        guard elapsedSeconds > 0, elapsedSeconds.isFinite else { return (0, 0) }
        let upload: Double = current.sentBytes >= previous.sentBytes
            ? Double(current.sentBytes - previous.sentBytes) / elapsedSeconds
            : 0
        let download: Double = current.receivedBytes >= previous.receivedBytes
            ? Double(current.receivedBytes - previous.receivedBytes) / elapsedSeconds
            : 0
        return (upload, download)
    }
}

public struct DeviceTelemetrySnapshot: Equatable, Sendable {
    public let cpu: CPUMetrics
    public let memory: MemoryMetrics
    public let storage: StorageMetrics
    public let battery: BatteryMetrics?
    public let network: NetworkMetrics
    public let sampledAt: Date

    public static let empty = DeviceTelemetrySnapshot(
        cpu: .zero,
        memory: .zero,
        storage: .zero,
        battery: nil,
        network: .disconnected,
        sampledAt: .distantPast
    )

    public init(
        cpu: CPUMetrics,
        memory: MemoryMetrics,
        storage: StorageMetrics,
        battery: BatteryMetrics?,
        network: NetworkMetrics,
        sampledAt: Date = Date()
    ) {
        self.cpu = cpu
        self.memory = memory
        self.storage = storage
        self.battery = battery
        self.network = network
        self.sampledAt = sampledAt
    }
}

// MARK: - Formatting

public enum TelemetryFormatter {
    public static func percent(_ value: Double) -> String {
        let clamped = min(100.0, max(0.0, value.isFinite ? value : 0))
        return String(format: "%.1f%%", clamped)
    }

    public static func wholePercent(_ value: Double) -> String {
        let clamped = min(100.0, max(0.0, value.isFinite ? value : 0))
        return String(format: "%.0f%%", clamped)
    }

    public static func decimalStorage(_ bytes: UInt64) -> String {
        let value = Double(bytes)
        let tb = 1_000_000_000_000.0
        let gb = 1_000_000_000.0
        let mb = 1_000_000.0
        let kb = 1_000.0

        if value >= tb {
            return String(format: "%.1f TB", value / tb)
        } else if value >= gb {
            return String(format: "%.1f GB", value / gb)
        } else if value >= mb {
            return String(format: "%.1f MB", value / mb)
        } else if value >= kb {
            return String(format: "%.1f kB", value / kb)
        }
        return "\(bytes) B"
    }

    public static func memorySize(_ bytes: UInt64) -> String {
        let value = Double(bytes)
        let gb = 1_073_741_824.0
        let mb = 1_048_576.0
        if value >= gb {
            return String(format: "%.1f GB", value / gb)
        }
        return String(format: "%.0f MB", value / mb)
    }

    public static func transferRate(_ bytesPerSecond: Double) -> String {
        let safe = max(0, bytesPerSecond.isFinite ? bytesPerSecond : 0)
        if safe < 1_000 {
            return String(format: "%.0f B/s", safe)
        } else if safe < 1_000_000 {
            return String(format: "%.1f kB/s", safe / 1_000.0)
        } else if safe < 1_000_000_000 {
            return String(format: "%.1f MB/s", safe / 1_000_000.0)
        }
        return String(format: "%.2f GB/s", safe / 1_000_000_000.0)
    }

    public static func compactMenuBarRate(upload: Double, download: Double) -> String {
        let up = max(0, upload.isFinite ? upload : 0)
        let down = max(0, download.isFinite ? download : 0)
        let arrow = down >= up ? "↓" : "↑"
        let value = max(up, down)
        if value < 1_000 {
            return "\(arrow)\(Int(value))B"
        } else if value < 1_000_000 {
            return String(format: "%@%.0fK", arrow, value / 1_000.0)
        }
        return String(format: "%@%.1fM", arrow, value / 1_000_000.0)
    }

    public static func temperature(_ celsius: Double) -> String {
        String(format: "%.1f°C", celsius)
    }
}
