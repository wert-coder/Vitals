import CSensors
import Foundation

final class ThermalSampler {
    func sample() -> ThermalMetrics {
        var cpuTemps: [Double] = []
        var dieTemps: [Double] = []
        var gpuTemps: [Double] = []
        var socTemps: [Double] = []
        var batteryTemps: [Double] = []

        let count = vitals_temp_count()
        for index in 0..<Int(count) {
            let namePointer = vitals_temp_name(Int32(index))
            guard let namePointer else { continue }
            let name = String(cString: namePointer)
            let value = vitals_temp_value(Int32(index))
            guard value.isFinite, value > 0, value < 150 else { continue }

            let lower = name.lowercased()
            if lower.contains("pacc") || lower.contains("eacc") {
                cpuTemps.append(value)
            } else if lower.contains("gpu mtr") || lower.contains("tdev") {
                gpuTemps.append(value)
            } else if lower.contains("soc mtr") || lower.contains("die temp") {
                socTemps.append(value)
            } else if lower.contains("tdie") || lower.contains("cpu") {
                dieTemps.append(value)
            } else if lower.contains("battery") || lower.contains("gas gauge") {
                batteryTemps.append(value)
            }
        }

        var cpuTemp = cpuTemps.max()
        if cpuTemp == nil {
            cpuTemp = dieTemps.max()
        }
        if cpuTemp == nil, let soc = socTemps.max() {
            cpuTemp = soc
        }
        if cpuTemp == nil {
            let smcTemp = vitals_smc_cpu_temp()
            if smcTemp.isFinite, smcTemp > 5, smcTemp < 150 {
                cpuTemp = smcTemp
            }
        }

        var fans: [Double] = []
        let fanCount = vitals_fan_count()
        if fanCount > 0 {
            for index in 0..<Int(fanCount) {
                let rpm = vitals_fan_rpm(Int32(index))
                if rpm.isFinite, rpm >= 0, rpm <= 20000 {
                    fans.append(rpm)
                }
            }
        }

        return ThermalMetrics(
            cpuTemp: cpuTemp,
            gpuTemp: gpuTemps.max(),
            socTemp: socTemps.max(),
            batteryTemp: batteryTemps.max(),
            fanRPMs: fans,
            thermalState: ProcessInfo.processInfo.thermalState
        )
    }
}
