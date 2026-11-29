import Darwin
import Foundation

public struct LANAddress: Sendable, Equatable, Identifiable, Hashable {
    public let interface: String
    public let address: String

    public init(interface: String, address: String) {
        self.interface = interface
        self.address = address
    }

    public var id: String { "\(interface)-\(address)" }
    public var displayLabel: String { "\(interface) · \(address)" }
}

public enum LANAddressResolver {
    private static let ignoredPrefixes = ["utun", "tun", "tap", "docker", "veth", "bridge", "awdl", "llw", "lo"]
    private static let preferred = ["en0", "en1", "en2", "eth0", "eth1"]

    public static func addresses() -> [LANAddress] {
        var candidates: [(Int, LANAddress)] = []
        var seen = Set<String>()
        var pointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&pointer) == 0, let first = pointer else { return [] }
        defer { freeifaddrs(pointer) }

        for entry in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let interface = entry.pointee
            let flags = Int32(interface.ifa_flags)
            guard (flags & IFF_UP) != 0, (flags & IFF_RUNNING) != 0 else { continue }
            guard let address = interface.ifa_addr, address.pointee.sa_family == UInt8(AF_INET) else { continue }

            let name = String(cString: interface.ifa_name)
            guard !ignoredPrefixes.contains(where: { name.hasPrefix($0) }) else { continue }

            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(address, socklen_t(address.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 else {
                continue
            }

            let ip = String(cString: host)
            guard !ip.hasPrefix("127."), !ip.hasPrefix("169.254.") else { continue }
            let item = LANAddress(interface: name, address: ip)
            guard seen.insert(item.id).inserted else { continue }

            let rank = preferred.firstIndex(of: name) ?? 20
            candidates.append((rank, item))
        }

        return candidates
            .sorted { lhs, rhs in
                if lhs.0 != rhs.0 { return lhs.0 < rhs.0 }
                if lhs.1.interface != rhs.1.interface { return lhs.1.interface < rhs.1.interface }
                return lhs.1.address < rhs.1.address
            }
            .map(\.1)
    }
}
