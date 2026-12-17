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

        var cpuTemp: Double?
        let smcCPU = vitals_smc_cpu_temp()
        if smcCPU.isFinite, smcCPU > 5, smcCPU < 150 {
            cpuTemp = smcCPU
        } else {
            cpuTemp = cpuTemps.max() ?? dieTemps.max() ?? socTemps.max()
        }

        let smcGPU = vitals_smc_gpu_temp()
        let gpuTemp = (smcGPU.isFinite && smcGPU > 5 && smcGPU < 150)
            ? smcGPU
            : gpuTemps.max()

        let smcSOC = vitals_smc_soc_temp()
        let socTemp = (smcSOC.isFinite && smcSOC > 5 && smcSOC < 150)
            ? smcSOC
            : socTemps.max()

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
            gpuTemp: gpuTemp,
            socTemp: socTemp,
            batteryTemp: batteryTemps.max(),
            fanRPMs: fans,
            thermalState: ProcessInfo.processInfo.thermalState
        )
    }
}
