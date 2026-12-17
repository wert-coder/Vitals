import Foundation

final class MemorySampler {
    func sample() -> MemoryMetrics {
        let total = ProcessInfo.processInfo.physicalMemory
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size
        )

        let result = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }

        guard result == KERN_SUCCESS else {
            return MemoryMetrics(total: total)
        }

        let pageSize = UInt64(vm_kernel_page_size)
        func bytes(_ pages: UInt32) -> UInt64 {
            UInt64(pages) * pageSize
        }

        let internalPages = bytes(stats.internal_page_count)
        let purgeable = bytes(stats.purgeable_count)
        let wired = bytes(stats.wire_count)
        let compressed = bytes(stats.compressor_page_count)
        let external = bytes(stats.external_page_count)
        let speculative = bytes(stats.speculative_count)

        let app = internalPages > purgeable ? internalPages - purgeable : 0
        let used = min(total, app + wired + compressed)
        let cached = min(total > used ? total - used : 0, external + purgeable + speculative)
        let free = total > used + cached ? total - used - cached : 0

        var swapUsed: UInt64 = 0
        var swapTotal: UInt64 = 0
        var swap = xsw_usage()
        var swapSize = MemoryLayout<xsw_usage>.size
        if sysctlbyname("vm.swapusage", &swap, &swapSize, nil, 0) == 0 {
            swapUsed = swap.xsu_used
            swapTotal = swap.xsu_total
        }

        var pressure = MemoryPressure.normal
        if let level = Sysctl.int32("kern.memorystatus_vm_pressure_level"),
           let parsed = MemoryPressure(rawValue: Int(level)) {
            pressure = parsed
        }

        return MemoryMetrics(
            total: total,
            used: used,
            app: app,
            wired: wired,
            compressed: compressed,
            cached: cached,
            free: free,
            swapUsed: swapUsed,
            swapTotal: swapTotal,
            pressure: pressure
        )
    }
}
