import Combine
import Foundation

final class MetricsStore: ObservableObject {
    @Published private(set) var state = MetricsState()
    private var history = MetricsHistory()

    init() {
        var initial = MetricsState()
        initial.chipName = Sysctl.string("machdep.cpu.brand_string") ?? "Mac"
        initial.uptime = ProcessInfo.processInfo.systemUptime
        state = initial
    }

    func apply(_ snapshot: MetricsSnapshot) {
        history.append(snapshot)

        var next = MetricsState()
        next.snapshot = snapshot
        next.history = history
        next.chipName = state.chipName
        next.uptime = ProcessInfo.processInfo.systemUptime
        state = next
    }
}

final class MetricsEngine {
    let store = MetricsStore()

    private let settings: SettingsStore
    private let queue = DispatchQueue(label: "com.vitals.metrics", qos: .utility)
    private var timer: DispatchSourceTimer?
    private var interval: TimeInterval
    private var isPaused = false
    private var cancellables = Set<AnyCancellable>()

    private let cpuSampler = CPUSampler()
    private let memorySampler = MemorySampler()
    private let thermalSampler = ThermalSampler()
    private let networkSampler = NetworkSampler()
    private let gpuSampler = GPUSampler()
    private let processSampler = ProcessSampler()

    init(settings: SettingsStore) {
        self.settings = settings
        self.interval = max(0.5, settings.refreshInterval)

        settings.$refreshInterval
            .dropFirst()
            .sink { [weak self] value in
                guard let self else { return }
                self.queue.async {
                    self.interval = max(0.5, value)
                    self.schedule()
                }
            }
            .store(in: &cancellables)
    }

    func start() {
        queue.async {
            self.schedule()
            self.tick()
        }
    }

    func stop() {
        queue.sync {
            self.timer?.cancel()
            self.timer = nil
            self.networkSampler.flush()
        }
    }

    func pause() {
        queue.async {
            self.isPaused = true
            self.timer?.cancel()
            self.timer = nil
        }
    }

    func resume() {
        queue.async {
            self.isPaused = false
            self.schedule()
            self.tick()
        }
    }

    private func schedule() {
        timer?.cancel()
        timer = nil
        guard !isPaused else { return }

        let source = DispatchSource.makeTimerSource(queue: queue)
        source.schedule(
            deadline: .now() + interval,
            repeating: interval,
            leeway: .milliseconds(150)
        )
        source.setEventHandler { [weak self] in
            self?.tick()
        }
        source.resume()
        timer = source
    }

    private func tick() {
        guard !isPaused else { return }

        let cpu = cpuSampler.sample()
        let memory = memorySampler.sample()
        let thermal = thermalSampler.sample()
        let network = networkSampler.sample()
        let gpu = gpuSampler.sample()
        let processes = processSampler.sample()

        let snapshot = MetricsSnapshot(
            cpu: cpu,
            memory: memory,
            thermal: thermal,
            network: network,
            gpu: gpu,
            topCPU: processes.cpu,
            topMemory: processes.memory
        )

        DispatchQueue.main.async {
            self.store.apply(snapshot)
        }
    }
}
