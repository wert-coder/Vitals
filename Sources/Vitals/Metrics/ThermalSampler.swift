import CSensors
import Foundation

final class ThermalSampler {
    func sample() -> ThermalMetrics {
        var cpuTemps: [Double] = []
        var dieTemps: [Double] = []
        var gpuTemps: [Double] = []
        var socTemps: [Double] = []
        var batteryTemps: [Double] = []

        /* AppleSMC is the primary source on Apple Silicon. IOHID sensors are
           only read for the categories SMC cannot provide, which keeps the
           sampling cheap. */
        let smcCPU = vitals_smc_cpu_temp()
        let smcGPU = vitals_smc_gpu_temp()
        let smcSOC = vitals_smc_soc_temp()
        let hasSMCCPU = isValid(smcCPU)
        let hasSMCGPU = isValid(smcGPU)
        let hasSMCSOC = isValid(smcSOC)

        let count = vitals_temp_count()
        for index in 0..<Int(count) {
            let namePointer = vitals_temp_name(Int32(index))
            guard let namePointer else { continue }
            let lower = String(cString: namePointer).lowercased()

            let isCPU = lower.contains("pacc") || lower.contains("eacc")
            let isDie = lower.contains("tdie") || lower.contains("cpu")
            let isGPU = lower.contains("gpu mtr") || lower.contains("tdev")
            let isSOC = lower.contains("soc mtr") || lower.contains("die temp")
            let isBattery = lower.contains("battery") || lower.contains("gas gauge")

            if (isCPU || isDie) && hasSMCCPU { continue }
            if isGPU && hasSMCGPU { continue }
            if isSOC && hasSMCSOC { continue }
            guard isCPU || isDie || isGPU || isSOC || isBattery else { continue }

            let value = vitals_temp_value(Int32(index))
            guard isValid(value) else { continue }

            if isCPU {
                cpuTemps.append(value)
            } else if isDie {
                dieTemps.append(value)
            } else if isGPU {
                gpuTemps.append(value)
            } else if isSOC {
                socTemps.append(value)
            } else if isBattery {
                batteryTemps.append(value)
            }
        }

        let cpuTemp = hasSMCCPU
            ? smcCPU
            : (cpuTemps.max() ?? dieTemps.max() ?? (hasSMCSOC ? smcSOC : socTemps.max()))
        let gpuTemp = hasSMCGPU ? smcGPU : gpuTemps.max()
        let socTemp = hasSMCSOC ? smcSOC : socTemps.max()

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

    private func isValid(_ value: Double) -> Bool {
        value.isFinite && value > 5 && value < 150
    }
}
