import Foundation

final class CPUSampler {
    private var previousTicks: [UInt32]?
    private var coreCount: Int = 0

    func sample() -> CPUMetrics {
        var cpuInfo: processor_info_array_t?
        var cpuInfoCount: mach_msg_type_number_t = 0
        var cpuCount: natural_t = 0

        let result = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &cpuCount,
            &cpuInfo,
            &cpuInfoCount
        )

        guard result == KERN_SUCCESS, let info = cpuInfo else {
            return CPUMetrics()
        }

        defer {
            let size = vm_size_t(cpuInfoCount) * vm_size_t(MemoryLayout<integer_t>.stride)
            vm_deallocate(
                mach_task_self_,
                vm_address_t(UInt(bitPattern: UnsafeMutableRawPointer(info))),
                size
            )
        }

        let cores = Int(cpuCount)
        let states = Int(CPU_STATE_MAX)
        coreCount = cores

        var current = [UInt32](repeating: 0, count: cores * states)
        for index in 0..<(cores * states) {
            current[index] = UInt32(bitPattern: info[index])
        }

        var perCore = [Double](repeating: 0, count: cores)
        var total = 0.0

        if let previous = previousTicks, previous.count == current.count {
            var sum = 0.0
            for core in 0..<cores {
                let base = core * states
                var deltaTotal: UInt64 = 0
                var deltaIdle: UInt64 = 0

                for state in 0..<states {
                    let index = base + state
                    let delta = current[index] >= previous[index]
                        ? UInt64(current[index] - previous[index])
                        : 0
                    deltaTotal += delta
                    if state == Int(CPU_STATE_IDLE) {
                        deltaIdle = delta
                    }
                }

                let usage = deltaTotal > 0
                    ? 1.0 - Double(deltaIdle) / Double(deltaTotal)
                    : 0
                perCore[core] = min(1, max(0, usage))
                sum += perCore[core]
            }
            total = cores > 0 ? sum / Double(cores) : 0
        }

        previousTicks = current
        return CPUMetrics(total: total, perCore: perCore)
    }
}
