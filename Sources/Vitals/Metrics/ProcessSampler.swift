import Foundation

final class ProcessSampler {
    private var previousTimes: [pid_t: UInt64] = [:]
    private var names: [pid_t: String] = [:]
    private var lastSample = Date.distantPast
    private var cachedCPU: [ProcessSample] = []
    private var cachedMemory: [ProcessSample] = []

    func sample() -> (cpu: [ProcessSample], memory: [ProcessSample]) {
        let now = Date()
        if now.timeIntervalSince(lastSample) < 1.8, !cachedMemory.isEmpty {
            return (cachedCPU, cachedMemory)
        }

        let elapsed = now.timeIntervalSince(lastSample)
        lastSample = now

        var pids = [pid_t](repeating: 0, count: 4096)
        let byteCount = Int32(pids.count * MemoryLayout<pid_t>.stride)
        let count = pids.withUnsafeMutableBytes { pointer in
            proc_listallpids(pointer.baseAddress, byteCount)
        }
        guard count > 0 else {
            return (cachedCPU, cachedMemory)
        }

        var currentTimes: [pid_t: UInt64] = [:]
        var samples: [ProcessSample] = []
        samples.reserveCapacity(Int(count))

        let ownPID = getpid()
        for pid in pids.prefix(Int(count)) {
            guard pid > 0, pid != ownPID else { continue }

            var usage = rusage_info_v4()
            let result = withUnsafeMutablePointer(to: &usage) { pointer in
                proc_pid_rusage(pid, 4, UnsafeMutableRawPointer(pointer).assumingMemoryBound(to: rusage_info_t?.self))
            }
            guard result == 0 else { continue }

            let totalTime = usage.ri_user_time + usage.ri_system_time
            currentTimes[pid] = totalTime

            var cpu = 0.0
            if let previous = previousTimes[pid], elapsed > 0, totalTime >= previous {
                let delta = Double(totalTime - previous)
                cpu = delta / 1_000_000_000.0 / elapsed
            }

            let memory = usage.ri_phys_footprint
            guard memory > 0 else { continue }

            samples.append(ProcessSample(
                pid: pid,
                name: name(for: pid),
                cpu: max(0, cpu),
                memory: memory
            ))
        }

        previousTimes = currentTimes

        let topCPU = Array(samples.sorted { $0.cpu > $1.cpu }.prefix(5))
        let topMemory = Array(samples.sorted { $0.memory > $1.memory }.prefix(5))

        if !topCPU.isEmpty { cachedCPU = topCPU }
        if !topMemory.isEmpty { cachedMemory = topMemory }

        return (topCPU, topMemory)
    }

    private func name(for pid: pid_t) -> String {
        if let cached = names[pid] {
            return cached
        }

        /* proc_name truncates long helper names (around 31 bytes), so the
           executable's own file name is preferred when it is available. */
        var result = ""
        var pathBuffer = [CChar](repeating: 0, count: 4096)
        let pathLength = pathBuffer.withUnsafeMutableBufferPointer { pointer in
            proc_pidpath(pid, pointer.baseAddress, UInt32(pointer.count))
        }
        if pathLength > 0 {
            result = URL(fileURLWithPath: String(cString: pathBuffer)).lastPathComponent
        }

        if result.isEmpty {
            var buffer = [CChar](repeating: 0, count: 256)
            let length = buffer.withUnsafeMutableBufferPointer { pointer in
                proc_name(pid, pointer.baseAddress, UInt32(pointer.count))
            }
            result = length > 0 ? String(cString: buffer) : ""
        }

        if result.isEmpty {
            result = "PID \(pid)"
        }

        if names.count > 800 {
            names.removeAll(keepingCapacity: true)
        }
        names[pid] = result
        return result
    }
}
