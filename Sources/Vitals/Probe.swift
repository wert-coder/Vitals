import CSensors
import Foundation

enum Probe {
    static func run() {
        let cpu = CPUSampler()
        let memory = MemorySampler()
        let thermal = ThermalSampler()
        let network = NetworkSampler()
        let gpu = GPUSampler()
        let processes = ProcessSampler()

        _ = cpu.sample()
        _ = network.sample()
        _ = processList(processes)

        Thread.sleep(forTimeInterval: 2.2)

        let cpuSample = cpu.sample()
        let memorySample = memory.sample()
        let thermalSample = thermal.sample()
        let networkSample = network.sample()
        let gpuSample = gpu.sample()
        let processSample = processes.sample()

        print("CPU: \(Fmt.percent(cpuSample.total))  cores: \(cpuSample.perCore.count)")
        print("Per core: " + cpuSample.perCore.map { Fmt.percent($0) }.joined(separator: " "))
        print("Memory: used \(Fmt.bytes(memorySample.used)) / \(Fmt.bytes(memorySample.total))  app \(Fmt.bytes(memorySample.app))  wired \(Fmt.bytes(memorySample.wired))  compressed \(Fmt.bytes(memorySample.compressed))  cached \(Fmt.bytes(memorySample.cached))  free \(Fmt.bytes(memorySample.free))")
        print("Memory pressure: \(memorySample.pressure.label)  swap: \(Fmt.bytes(memorySample.swapUsed)) / \(Fmt.bytes(memorySample.swapTotal))")
        print("Temps: CPU \(temperatureText(thermalSample.cpuTemp))  GPU \(temperatureText(thermalSample.gpuTemp))  SOC \(temperatureText(thermalSample.socTemp))  battery \(temperatureText(thermalSample.batteryTemp))")
        print("Fans: \(thermalSample.fanRPMs.isEmpty ? "none" : thermalSample.fanRPMs.map { Fmt.rpm($0) }.joined(separator: ", "))  (count \(vitals_fan_count()))  SMC CPU temp: \(String(format: "%.2f", vitals_smc_cpu_temp()))")
        print("Thermal state: \(thermalSample.thermalState.rawValue)")
        print("Network: down \(Fmt.rate(networkSample.downBytesPerSecond))  up \(Fmt.rate(networkSample.upBytesPerSecond))  today \(Fmt.bytes(networkSample.todayDown)) down / \(Fmt.bytes(networkSample.todayUp)) up  session \(Fmt.bytes(networkSample.totalDown)) down / \(Fmt.bytes(networkSample.totalUp)) up")
        if let gpuSample {
            print("GPU: \(Fmt.percent(gpuSample.utilization))  memory \(gpuSample.memoryUsed.map { Fmt.bytes($0) } ?? "—")")
        } else {
            print("GPU: unavailable")
        }

        print("Top CPU:")
        for process in processSample.cpu.prefix(5) {
            print("  \(process.name)  \(Fmt.percent(process.cpu))  \(Fmt.bytes(process.memory))")
        }
        print("Top memory:")
        for process in processSample.memory.prefix(5) {
            print("  \(process.name)  \(Fmt.bytes(process.memory))  \(Fmt.percent(process.cpu))")
        }

        print("Sensors (\(vitals_temp_count())):")
        for index in 0..<Int(vitals_temp_count()) {
            let name = vitals_temp_name(Int32(index)).map { String(cString: $0) } ?? "?"
            let value = vitals_temp_value(Int32(index))
            print("  \(name): \(String(format: "%.2f", value))")
        }
    }

    private static func processList(_ sampler: ProcessSampler) {
        _ = sampler.sample()
    }

    private static func temperatureText(_ value: Double?) -> String {
        guard let value else { return "—" }
        return String(format: "%.1f°C", value)
    }
}
