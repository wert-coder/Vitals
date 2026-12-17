import Foundation

final class NetworkSampler {
    private struct Counters {
        var down: UInt32
        var up: UInt32
    }

    private enum Keys {
        static let day = "network.today.day"
        static let down = "network.today.down"
        static let up = "network.today.up"
    }

    private let defaults: UserDefaults
    private var previous: [String: Counters] = [:]
    private var lastSample = Date.distantPast
    private var downRate = 0.0
    private var upRate = 0.0
    private var totalDown: UInt64 = 0
    private var totalUp: UInt64 = 0
    private var todayDown: UInt64 = 0
    private var todayUp: UInt64 = 0
    private var dayKey: String
    private var lastPersist = Date.distantPast
    private var dirty = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.dayKey = Self.currentDayKey()

        /* Resume today's tracked totals only if they belong to the same calendar day. */
        if defaults.string(forKey: Keys.day) == dayKey {
            todayDown = UInt64(max(0, (defaults.object(forKey: Keys.down) as? NSNumber)?.uint64Value ?? 0))
            todayUp = UInt64(max(0, (defaults.object(forKey: Keys.up) as? NSNumber)?.uint64Value ?? 0))
        } else {
            persist(force: true)
        }
    }

    func sample() -> NetworkMetrics {
        rolloverIfNeeded()

        var addressList: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&addressList) == 0, let first = addressList else {
            return snapshot()
        }
        defer { freeifaddrs(first) }

        var current: [String: Counters] = [:]
        var pointer: UnsafeMutablePointer<ifaddrs>? = first

        while let entry = pointer {
            let interface = entry.pointee
            if let address = interface.ifa_addr,
               address.pointee.sa_family == UInt8(AF_LINK),
               let data = interface.ifa_data,
               (interface.ifa_flags & UInt32(IFF_UP)) != 0 {
                let name = String(cString: interface.ifa_name)
                if isPhysical(name) {
                    /* getifaddrs exposes 32-bit if_data counters; track each
                       interface separately so wraps and reconnects are handled. */
                    let stats = data.assumingMemoryBound(to: if_data.self).pointee
                    current[name] = Counters(down: stats.ifi_ibytes, up: stats.ifi_obytes)
                }
            }
            pointer = interface.ifa_next
        }

        let now = Date()
        let elapsed = now.timeIntervalSince(lastSample)

        if elapsed > 0, lastSample != .distantPast {
            var deltaDown: UInt64 = 0
            var deltaUp: UInt64 = 0
            for (name, counters) in current {
                guard let old = previous[name] else { continue }
                deltaDown += Self.delta(from: old.down, to: counters.down)
                deltaUp += Self.delta(from: old.up, to: counters.up)
            }

            downRate = Double(deltaDown) / elapsed
            upRate = Double(deltaUp) / elapsed
            totalDown += deltaDown
            totalUp += deltaUp
            todayDown += deltaDown
            todayUp += deltaUp

            if deltaDown + deltaUp > 0 {
                dirty = true
            }
        }

        previous = current
        lastSample = now

        if dirty, now.timeIntervalSince(lastPersist) > 10 {
            persist(force: true)
        }

        return snapshot()
    }

    func flush() {
        persist(force: true)
    }

    private func snapshot() -> NetworkMetrics {
        NetworkMetrics(
            downBytesPerSecond: downRate,
            upBytesPerSecond: upRate,
            totalDown: totalDown,
            totalUp: totalUp,
            todayDown: todayDown,
            todayUp: todayUp
        )
    }

    private func rolloverIfNeeded() {
        let key = Self.currentDayKey()
        guard key != dayKey else { return }
        dayKey = key
        todayDown = 0
        todayUp = 0
        persist(force: true)
    }

    private func persist(force: Bool = false) {
        if !force && !dirty {
            return
        }
        defaults.set(dayKey, forKey: Keys.day)
        defaults.set(NSNumber(value: todayDown), forKey: Keys.down)
        defaults.set(NSNumber(value: todayUp), forKey: Keys.up)
        lastPersist = Date()
        dirty = false
    }

    private static func currentDayKey() -> String {
        let formatter = DateFormatter()
        formatter.calendar = .current
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }

    private static func delta(from old: UInt32, to new: UInt32) -> UInt64 {
        if new >= old {
            return UInt64(new - old)
        }
        if old > 0xF000_0000 {
            /* 32-bit counter wrapped. */
            return UInt64(UInt32.max - old) + UInt64(new) + 1
        }
        /* Interface restarted its counters. */
        return UInt64(new)
    }

    private func isPhysical(_ name: String) -> Bool {
        if name == "lo0" { return false }
        if name.hasPrefix("en") { return true }
        if name.hasPrefix("pdp_ip") { return true }
        return false
    }
}
