import AppKit

let arguments = CommandLine.arguments

if arguments.contains("--probe") {
    Probe.run()
    exit(0)
}

if let renderIndex = arguments.firstIndex(of: "--render"), arguments.count > renderIndex + 1 {
    MainActor.assumeIsolated {
        Render.run()
    }
    exit(0)
}

guard SingleInstance.acquire() else {
    SingleInstance.notifyExisting()
    exit(0)
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.setActivationPolicy(.accessory)
application.run()
