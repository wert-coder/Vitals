import Foundation
import IOKit

final class GPUSampler {
    func sample() -> GPUMetrics? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(
            kIOMainPortDefault,
            IOServiceMatching("IOAccelerator"),
            &iterator
        ) == KERN_SUCCESS else {
            return nil
        }

        var bestUtilization = 0
        var bestMemory: UInt64 = 0
        var found = false
        var entry = IOIteratorNext(iterator)

        while entry != 0 {
            if let property = IORegistryEntryCreateCFProperty(
                entry,
                "PerformanceStatistics" as CFString,
                kCFAllocatorDefault,
                0
            )?.takeRetainedValue(), let statistics = property as? [String: Any] {
                found = true

                if let device = statistics["Device Utilization %"] as? NSNumber {
                    bestUtilization = max(bestUtilization, device.intValue)
                } else {
                    for key in ["Renderer Utilization %", "Tiler Utilization %"] {
                        if let value = statistics[key] as? NSNumber {
                            bestUtilization = max(bestUtilization, value.intValue)
                        }
                    }
                }

                if let value = statistics["In use system memory"] as? NSNumber {
                    bestMemory = max(bestMemory, value.uint64Value)
                }
            }

            IOObjectRelease(entry)
            entry = IOIteratorNext(iterator)
        }

        IOObjectRelease(iterator)

        guard found else { return nil }
        return GPUMetrics(
            utilization: min(1, max(0, Double(bestUtilization) / 100.0)),
            memoryUsed: bestMemory > 0 ? bestMemory : nil
        )
    }
}
