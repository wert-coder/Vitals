import Foundation

enum Fmt {
    static func percent(_ value: Double) -> String {
        let clamped = max(0, value)
        return "\(Int((clamped * 100).rounded()))%"
    }

    static func bytes(_ value: UInt64) -> String {
        let units = ["B", "KB", "MB", "GB", "TB"]
        var amount = Double(value)
        var index = 0
        while amount >= 1024 && index < units.count - 1 {
            amount /= 1024
            index += 1
        }
        if index == 0 {
            return "\(Int(amount)) B"
        }
        let decimals: Int = amount >= 100 ? 0 : 1
        return String(format: "%.\(decimals)f", amount) + " " + units[index]
    }

    static func bytesShort(_ value: UInt64) -> String {
        let units = ["B", "K", "M", "G", "T"]
        var amount = Double(value)
        var index = 0
        while amount >= 1024 && index < units.count - 1 {
            amount /= 1024
            index += 1
        }
        if index == 0 {
            return "\(Int(amount))B"
        }
        let decimals: Int = amount >= 100 ? 0 : 1
        return String(format: "%.\(decimals)f", amount) + units[index]
    }

    static func rate(_ bytesPerSecond: Double) -> String {
        bytes(UInt64(max(0, bytesPerSecond))) + "/s"
    }

    static func temperature(_ celsius: Double, unit: TempUnit, decimals: Int = 0) -> String {
        let value = unit.convert(celsius)
        return String(format: "%.\(decimals)f", value) + "°"
    }

    static func rpm(_ value: Double) -> String {
        "\(Int(value.rounded())) rpm"
    }

    static func processPercent(_ value: Double) -> String {
        let percent = max(0, value) * 100
        if percent < 9.95 {
            return String(format: "%.1f%%", percent)
        }
        return "\(Int(percent.rounded()))%"
    }

}

enum Sysctl {
    static func int32(_ name: String) -> Int32? {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return nil }
        return value
    }
}
