import AppKit

/// `--selftest <folder> --bench`: how much processor and memory each situation takes. Windows stay beneath everything.
@MainActor enum Bench {
    struct Use { let cpu: Double, wall: Double, wakes: UInt64, mem: Double, peak: Double }
    private static let tick: Double = { var t = mach_timebase_info_data_t(); mach_timebase_info(&t); return Double(t.numer) / Double(t.denom) / 1e9 }()
    static func use() -> Use { var u = rusage_info_v4(); _ = withUnsafeMutablePointer(to: &u) { $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(getpid(), RUSAGE_INFO_V4, $0) } }; return Use(cpu: Double(u.ri_user_time + u.ri_system_time) * tick, wall: ProcessInfo.processInfo.systemUptime, wakes: u.ri_interrupt_wkups + u.ri_pkg_idle_wkups, mem: Double(u.ri_phys_footprint) / 1e6, peak: Double(u.ri_lifetime_max_phys_footprint) / 1e6) }
    static func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }
    static func say(_ s: String) { print(s); fflush(stdout) }
    static func report(_ n: String, _ a: Use, _ extra: String = "") { let b = use(), t = b.wall - a.wall; say(String(format: "%@ | %.2f %% CPU | %.0f MB | %.1f desp/s | %.2f s %@", n.padding(toLength: 34, withPad: " ", startingAt: 0), (b.cpu - a.cpu) / t * 100, b.mem, Double(b.wakes - a.wakes) / t, t, extra)) }
    static func rest(_ n: String, _ s: Double, _ extra: () -> String = { "" }) async { await wait(1); let a = use(); await wait(s); report(n, a, extra()) }
    static func end() { say(String(format: "pic de memòria %.0f MB", use().peak)); exit(0) }
    static func run(_ d: AppDelegate, _ dir: String) async {
        let m = d.model!, w = d.window!, s = SystemSound(); var t = ProcessInfo.processInfo.systemUptime; for _ in 0..<20 { _ = s.voices() }; say(String(format: "mirar quines apps sonen: %.2f ms", (ProcessInfo.processInfo.systemUptime - t) * 50))
        m.watched = true; await rest("oberta i a la vista", 10); m.watched = false
        // The mixing itself, for one hour of stereo sound at 48 kHz
        let n = 512, x = (0..<n * 2).map { Float(sin(Double($0) * 0.05)) }; var y = [Float](repeating: 0, count: n * 2), g: Float = 1; let a = use(); for i in 0..<48000 * 3600 / n { y.withUnsafeMutableBufferPointer { memset($0.baseAddress!, 0, n * 8) }; _ = Mix.run(x, 2, &y, 2, -1, n, &g, i % 200 < 100 ? 0.25 : 0.8) }; let b = use(); say(String(format: "barrejar 1 h de so: %.2f s de CPU (%.4f %% per app)", b.cpu - a.cpu, (b.cpu - a.cpu) / 36)); if y[0] > 9 { print(y) }
        let m0 = use().mem; for _ in 0..<100 { d.togglePanel(); await wait(0.03); d.closePanel(); await wait(0.01) }; for _ in 0..<2000 { _ = s.voices() }; await wait(1); say(String(format: "memòria: %.0f MB → 100 obertures i 2000 lectures %.0f MB", m0, use().mem)); t = 0
        w.performClose(nil); m.watched = false; await rest("tancada, a la barra", 15); end()
    }
}
