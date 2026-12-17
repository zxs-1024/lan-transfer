import Darwin
import Foundation
import IOKit
import IOKit.ps
import SystemConfiguration
import LANTransferCore

enum MonitorSamplingMode: Equatable {
    case idle
    case lightweight(needMemory: Bool, needNetwork: Bool)
    case full
}

@MainActor
final class SystemMonitorService: ObservableObject {
    @Published private(set) var snapshot: DeviceTelemetrySnapshot = .empty
    @Published private(set) var cpuHistory: [Double] = []

    private let maxHistoryPoints = 60
    private let samplerQueue = DispatchQueue(label: "com.lantransfer.sysmonitor", qos: .utility)
    private let collector = NativeTelemetryCollector()
    private var timer: DispatchSourceTimer?
    private var mode: MonitorSamplingMode = .idle
    private var samplingGeneration: UInt64 = 0
    private var preferredInterfaceProvider: (() -> String?)?

    func configurePreferredInterface(_ provider: @escaping () -> String?) {
        preferredInterfaceProvider = provider
    }

    func setSamplingMode(_ newMode: MonitorSamplingMode) {
        guard mode != newMode else { return }
        mode = newMode
        samplingGeneration &+= 1
        let generation = samplingGeneration
        stopTimer()

        switch newMode {
        case .idle:
            return
        case .lightweight(let needMemory, let needNetwork):
            scheduleTimer(interval: 2.0, full: false, needMemory: needMemory, needNetwork: needNetwork)
            triggerSample(full: false, needMemory: needMemory, needNetwork: needNetwork)
        case .full:
            scheduleTimer(interval: 1.0, full: true, needMemory: true, needNetwork: true)
            triggerSample(full: true, needMemory: true, needNetwork: true)
            // Short follow-up to establish non-zero CPU/network delta immediately after opening monitor
            samplerQueue.asyncAfter(deadline: .now() + 0.28) { [weak self] in
                Task { @MainActor [weak self] in
                    guard let self, self.mode == .full, self.samplingGeneration == generation else { return }
                    self.triggerSample(full: true, needMemory: true, needNetwork: true)
                }
            }
        }
    }

    func refreshNow() {
        switch mode {
        case .idle:
            triggerSample(full: true, needMemory: true, needNetwork: true, allowIdle: true)
        case .lightweight(let needMemory, let needNetwork):
            triggerSample(full: false, needMemory: needMemory, needNetwork: needNetwork)
        case .full:
            triggerSample(full: true, needMemory: true, needNetwork: true)
        }
    }

    deinit {
        timer?.cancel()
    }

    private func stopTimer() {
        timer?.cancel()
        timer = nil
    }

    private func scheduleTimer(interval: TimeInterval, full: Bool, needMemory: Bool, needNetwork: Bool) {
        let source = DispatchSource.makeTimerSource(queue: samplerQueue)
        let leewayMs = full ? 100 : 250
        source.schedule(
            deadline: .now() + interval,
            repeating: interval,
            leeway: .milliseconds(leewayMs)
        )
        source.setEventHandler { [weak self] in
            Task { @MainActor [weak self] in
                self?.triggerSample(full: full, needMemory: needMemory, needNetwork: needNetwork)
            }
        }
        timer = source
        source.resume()
    }

    private func triggerSample(full: Bool, needMemory: Bool, needNetwork: Bool, allowIdle: Bool = false) {
        let preferredIface = preferredInterfaceProvider?()
        let collector = self.collector
        let generation = samplingGeneration

        samplerQueue.async { [weak self] in
            let next = collector.collect(
                full: full,
                needMemory: needMemory,
                needNetwork: needNetwork,
                preferredInterface: preferredIface
            )
            Task { @MainActor [weak self] in
                guard let self else { return }
                guard allowIdle || (self.mode != .idle && self.samplingGeneration == generation) else { return }
                self.snapshot = next
                if full && self.mode == .full {
                    self.cpuHistory.append(next.cpu.totalPercent)
                    if self.cpuHistory.count > self.maxHistoryPoints {
                        self.cpuHistory.removeFirst(self.cpuHistory.count - self.maxHistoryPoints)
                    }
                }
            }
        }
    }
}

private final class NativeTelemetryCollector: @unchecked Sendable {
    private static let ignoredPrefixes = ["utun", "tun", "tap", "docker", "veth", "bridge", "awdl", "llw", "lo"]

    private let hostPort: host_t = mach_host_self()
    private var lastSnapshot: DeviceTelemetrySnapshot = .empty
    private var previousCPUTicks: CPUTicks?
    private var previousNetworkCounters: NetworkByteCounters?
    private var previousNetworkSampleTime: Date?
    private var cachedInterfaceTypes: [String: NetworkConnectionKind] = [:]
    private var interfaceTypeCacheDate: Date = .distantPast

    func collect(
        full: Bool,
        needMemory: Bool,
        needNetwork: Bool,
        preferredInterface: String?
    ) -> DeviceTelemetrySnapshot {
        let now = Date()
        let previous = lastSnapshot
        let cpu = sampleCPU(fallback: previous.cpu)
        let memory = (full || needMemory) ? sampleMemory() : previous.memory
        let storage = full ? sampleStorage() : previous.storage
        let battery = full ? sampleBattery() : previous.battery
        let network = (full || needNetwork)
            ? sampleNetwork(now: now, preferredInterface: preferredInterface)
            : previous.network

        let next = DeviceTelemetrySnapshot(
            cpu: cpu,
            memory: memory,
            storage: storage,
            battery: battery,
            network: network,
            sampledAt: now
        )
        lastSnapshot = next
        return next
    }

    // MARK: - CPU

    private func sampleCPU(fallback: CPUMetrics) -> CPUMetrics {
        var count = mach_msg_type_number_t(
            MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride
        )
        var info = host_cpu_load_info_data_t()
        let result = withUnsafeMutablePointer(to: &info) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics(hostPort, HOST_CPU_LOAD_INFO, intPtr, &count)
            }
        }
        guard result == KERN_SUCCESS else { return fallback }

        let ticks = CPUTicks(
            user: UInt64(info.cpu_ticks.0),
            system: UInt64(info.cpu_ticks.1),
            idle: UInt64(info.cpu_ticks.2),
            nice: UInt64(info.cpu_ticks.3)
        )
        defer { previousCPUTicks = ticks }

        guard let previous = previousCPUTicks,
              let computed = CPUMetrics.compute(previous: previous, current: ticks) else {
            return fallback
        }
        return computed
    }

    // MARK: - Memory

    private func sampleMemory() -> MemoryMetrics {
        let totalBytes = ProcessInfo.processInfo.physicalMemory
        var pageSize: vm_size_t = 0
        host_page_size(hostPort, &pageSize)
        let resolvedPageSize = pageSize > 0 ? UInt64(pageSize) : 4096

        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride
        )
        var vmStat = vm_statistics64_data_t()
        let result = withUnsafeMutablePointer(to: &vmStat) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(hostPort, HOST_VM_INFO64, intPtr, &count)
            }
        }
        guard result == KERN_SUCCESS else { return .zero }

        var pressureLevel: Int32 = 1
        var levelSize = MemoryLayout<Int32>.size
        _ = sysctlbyname("kern.memorystatus_vm_pressure_level", &pressureLevel, &levelSize, nil, 0)

        return MemoryMetrics.compute(
            totalBytes: totalBytes,
            pageSize: resolvedPageSize,
            activePages: UInt64(vmStat.active_count),
            wiredPages: UInt64(vmStat.wire_count),
            compressedPages: UInt64(vmStat.compressor_page_count),
            internalPages: UInt64(vmStat.internal_page_count),
            purgeablePages: UInt64(vmStat.purgeable_count),
            pressureLevel: pressureLevel
        )
    }

    // MARK: - Storage

    private func sampleStorage() -> StorageMetrics {
        let keys: Set<URLResourceKey> = [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]
        // Query user home container first for App Sandbox compatibility, then fall back to root volume.
        let candidates = [
            URL(fileURLWithPath: NSHomeDirectory()),
            URL(fileURLWithPath: "/")
        ]
        for candidate in candidates {
            guard let values = try? candidate.resourceValues(forKeys: keys),
                  let totalValue = values.volumeTotalCapacity,
                  totalValue > 0 else {
                continue
            }
            let total = Int64(totalValue)
            let available: Int64
            if let important = values.volumeAvailableCapacityForImportantUsage {
                available = important
            } else {
                available = Int64(values.volumeAvailableCapacity ?? 0)
            }
            return StorageMetrics.compute(totalBytes: total, availableBytes: available)
        }
        return .zero
    }

    // MARK: - Battery

    private func sampleBattery() -> BatteryMetrics? {
        var iopsBattery: BatteryMetrics?

        // Primary App Sandbox-safe path via public IOKit Power Sources API
        if let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
           let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] {
            for item in list {
                guard let desc = IOPSGetPowerSourceDescription(blob, item)?.takeUnretainedValue() as? [String: Any] else {
                    continue
                }
                if let parsed = BatteryMetrics.fromPowerSourceDescription(desc) {
                    iopsBattery = parsed
                    break
                }
            }
        }

        var chargePercent = iopsBattery?.chargePercent
        var powerSource = iopsBattery?.powerSource ?? .acPower
        var foundBatterySource = iopsBattery != nil
        var cycleCount: Int?
        var temperatureCelsius: Double?
        var maxCapacityPercent: Double?

        // Optional enrichment from AppleSmartBattery (may be unavailable under strict App Sandbox)
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        if service != 0 {
            defer { IOObjectRelease(service) }
            var propsRef: Unmanaged<CFMutableDictionary>?
            if IORegistryEntryCreateCFProperties(service, &propsRef, kCFAllocatorDefault, 0) == KERN_SUCCESS,
               let dict = propsRef?.takeRetainedValue() as? [String: Any] {
                foundBatterySource = true

                if chargePercent == nil {
                    let rawCur = numberValue(dict["AppleRawCurrentCapacity"]) ?? numberValue(dict["CurrentCapacity"])
                    let rawMax = numberValue(dict["AppleRawMaxCapacity"]) ?? numberValue(dict["MaxCapacity"])
                    if let rawCur, let rawMax, rawMax > 0 {
                        chargePercent = (rawCur / rawMax) * 100.0
                    }
                }

                if iopsBattery == nil {
                    if let isCharging = dict["IsCharging"] as? Bool, isCharging {
                        powerSource = .charging
                    } else if let ext = dict["ExternalConnected"] as? Bool {
                        powerSource = ext ? .acPower : .battery
                    }
                }

                if let cycles = numberValue(dict["CycleCount"]) {
                    cycleCount = Int(cycles)
                }

                if let rawTemp = numberValue(dict["Temperature"]) {
                    temperatureCelsius = BatteryMetrics.parseTemperatureCelsius(raw: rawTemp)
                }

                let rawMaxCap = numberValue(dict["AppleRawMaxCapacity"])
                let maxCap = numberValue(dict["MaxCapacity"])
                let designCap = numberValue(dict["DesignCapacity"])
                maxCapacityPercent = BatteryMetrics.computeHealthPercent(
                    rawMaxCapacity: rawMaxCap,
                    maxCapacity: maxCap,
                    designCapacity: designCap
                )
            }
        }

        guard foundBatterySource, let charge = chargePercent else {
            return nil
        }

        return BatteryMetrics(
            chargePercent: charge,
            powerSource: powerSource,
            maxCapacityPercent: maxCapacityPercent,
            cycleCount: cycleCount,
            temperatureCelsius: temperatureCelsius
        )
    }

    private func numberValue(_ any: Any?) -> Double? {
        if let number = any as? NSNumber {
            return number.doubleValue
        }
        return nil
    }

    // MARK: - Network

    private func sampleNetwork(now: Date, preferredInterface: String?) -> NetworkMetrics {
        let addresses = LANAddressResolver.addresses()
        let activeAddress: LANAddress?
        if let preferredInterface,
           let matched = addresses.first(where: { $0.interface == preferredInterface }) {
            activeAddress = matched
        } else {
            activeAddress = addresses.first
        }

        let counters = readActiveInterfaceCounters()
        let speeds: (upload: Double, download: Double)
        if let prevCounters = previousNetworkCounters, let prevTime = previousNetworkSampleTime {
            speeds = NetworkMetrics.computeSpeed(
                previous: prevCounters,
                current: counters,
                elapsedSeconds: now.timeIntervalSince(prevTime)
            )
        } else {
            speeds = (0, 0)
        }
        previousNetworkCounters = counters
        previousNetworkSampleTime = now

        guard let activeAddress else {
            return NetworkMetrics(
                connectionKind: .disconnected,
                interfaceName: nil,
                localIP: nil,
                uploadBytesPerSecond: speeds.upload,
                downloadBytesPerSecond: speeds.download
            )
        }

        let kind = connectionKind(for: activeAddress.interface, now: now)
        return NetworkMetrics(
            connectionKind: kind,
            interfaceName: activeAddress.interface,
            localIP: activeAddress.address,
            uploadBytesPerSecond: speeds.upload,
            downloadBytesPerSecond: speeds.download
        )
    }

    private func readActiveInterfaceCounters() -> NetworkByteCounters {
        var pointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&pointer) == 0, let first = pointer else {
            return NetworkByteCounters(receivedBytes: 0, sentBytes: 0)
        }
        defer { freeifaddrs(pointer) }

        var rx: UInt64 = 0
        var tx: UInt64 = 0

        for entry in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let iface = entry.pointee
            let flags = Int32(iface.ifa_flags)
            guard (flags & IFF_UP) != 0, (flags & IFF_RUNNING) != 0 else { continue }
            guard let addr = iface.ifa_addr, addr.pointee.sa_family == UInt8(AF_LINK) else { continue }
            guard let rawData = iface.ifa_data else { continue }

            let name = String(cString: iface.ifa_name)
            guard !Self.ignoredPrefixes.contains(where: { name.hasPrefix($0) }) else { continue }

            let data = rawData.assumingMemoryBound(to: if_data.self).pointee
            rx &+= UInt64(data.ifi_ibytes)
            tx &+= UInt64(data.ifi_obytes)
        }

        return NetworkByteCounters(receivedBytes: rx, sentBytes: tx)
    }

    private func connectionKind(for interfaceName: String, now: Date) -> NetworkConnectionKind {
        if now.timeIntervalSince(interfaceTypeCacheDate) > 15.0 || cachedInterfaceTypes.isEmpty {
            var map: [String: NetworkConnectionKind] = [:]
            if let interfaces = SCNetworkInterfaceCopyAll() as? [SCNetworkInterface] {
                for iface in interfaces {
                    guard let bsdName = SCNetworkInterfaceGetBSDName(iface) as String? else { continue }
                    let type = SCNetworkInterfaceGetInterfaceType(iface)
                    if type == kSCNetworkInterfaceTypeIEEE80211 {
                        map[bsdName] = .wifi
                    } else if type == kSCNetworkInterfaceTypeEthernet {
                        map[bsdName] = .ethernet
                    } else {
                        map[bsdName] = .other
                    }
                }
            }
            cachedInterfaceTypes = map
            interfaceTypeCacheDate = now
        }
        return cachedInterfaceTypes[interfaceName] ?? .other
    }
}
