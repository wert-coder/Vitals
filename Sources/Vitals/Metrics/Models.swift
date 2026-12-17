import Foundation

enum MemoryPressure: Int {
    case normal = 1
    case warning = 2
    case critical = 4

    var label: String {
        switch self {
        case .normal: return "Normal"
        case .warning: return "Warning"
        case .critical: return "Critical"
        }
    }
}

enum TempUnit: String, CaseIterable, Identifiable {
    case celsius
    case fahrenheit

    var id: String { rawValue }

    var title: String {
        switch self {
        case .celsius: return "Celsius (°C)"
        case .fahrenheit: return "Fahrenheit (°F)"
        }
    }

    func convert(_ celsius: Double) -> Double {
        switch self {
        case .celsius: return celsius
        case .fahrenheit: return celsius * 9.0 / 5.0 + 32.0
        }
    }
}

enum MenuBarDisplay: String, CaseIterable, Identifiable {
    case iconCPUAndTemp
    case iconCPU
    case iconOnly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .iconCPUAndTemp: return "Icon, CPU & Temperature"
        case .iconCPU: return "Icon & CPU"
        case .iconOnly: return "Icon Only"
        }
    }
}

struct CPUMetrics {
    var total: Double = 0
    var perCore: [Double] = []
}

struct MemoryMetrics {
    var total: UInt64 = 0
    var used: UInt64 = 0
    var app: UInt64 = 0
    var wired: UInt64 = 0
    var compressed: UInt64 = 0
    var cached: UInt64 = 0
    var free: UInt64 = 0
    var swapUsed: UInt64 = 0
    var swapTotal: UInt64 = 0
    var pressure: MemoryPressure = .normal

    var usageFraction: Double {
        guard total > 0 else { return 0 }
        return min(1, Double(used) / Double(total))
    }
}

struct ThermalMetrics {
    var cpuTemp: Double?
    var gpuTemp: Double?
    var socTemp: Double?
    var batteryTemp: Double?
    var fanRPMs: [Double] = []
    var thermalState: ProcessInfo.ThermalState = .nominal
}

enum NetworkScope: String, CaseIterable, Identifiable {
    case live
    case today
    case session

    var id: String { rawValue }

    var title: String {
        switch self {
        case .live: return "Live"
        case .today: return "Today"
        case .session: return "Session"
        }
    }
}

struct NetworkMetrics {
    var downBytesPerSecond: Double = 0
    var upBytesPerSecond: Double = 0
    var totalDown: UInt64 = 0
    var totalUp: UInt64 = 0
    var todayDown: UInt64 = 0
    var todayUp: UInt64 = 0
}

struct GPUMetrics {
    var utilization: Double = 0
    var memoryUsed: UInt64?
}

struct ProcessSample: Identifiable {
    var id: pid_t { pid }
    var pid: pid_t
    var name: String
    var cpu: Double
    var memory: UInt64
}

struct MetricsSnapshot {
    var cpu = CPUMetrics()
    var memory = MemoryMetrics()
    var thermal = ThermalMetrics()
    var network = NetworkMetrics()
    var gpu: GPUMetrics?
    var topCPU: [ProcessSample] = []
    var topMemory: [ProcessSample] = []
}

struct MetricsHistory {
    var cpu: [Double] = []
    var memory: [Double] = []
    var temp: [Double] = []
    var netDown: [Double] = []
    var netUp: [Double] = []
    var gpu: [Double] = []

    mutating func append(_ snapshot: MetricsSnapshot, limit: Int = 60) {
        push(&cpu, snapshot.cpu.total, limit: limit)
        push(&memory, snapshot.memory.usageFraction, limit: limit)
        if let temperature = snapshot.thermal.cpuTemp {
            push(&temp, temperature, limit: limit)
        } else if let last = temp.last {
            push(&temp, last, limit: limit)
        } else {
            push(&temp, 0, limit: limit)
        }
        push(&netDown, snapshot.network.downBytesPerSecond, limit: limit)
        push(&netUp, snapshot.network.upBytesPerSecond, limit: limit)
        if let gpuMetrics = snapshot.gpu {
            push(&gpu, gpuMetrics.utilization, limit: limit)
        }
    }

    private func push(_ array: inout [Double], _ value: Double, limit: Int) {
        array.append(value)
        if array.count > limit {
            array.removeFirst(array.count - limit)
        }
    }
}

struct MetricsState {
    var snapshot = MetricsSnapshot()
    var history = MetricsHistory()
    var chipName: String = "Mac"
    var uptime: TimeInterval = 0
}
