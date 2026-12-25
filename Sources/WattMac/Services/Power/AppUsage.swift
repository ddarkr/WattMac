import AppKit
import Darwin

struct AppUsage {
    struct Counter {
        let start: UInt64
        let cpu: UInt64
        let time: UInt64

        func percent(since previous: Counter) -> Double? {
            // Both rusage times and mach_absolute_time are in Mach ticks, not nanoseconds.
            guard start == previous.start, time > previous.time, cpu > previous.cpu else { return nil }
            return 100 * Double(cpu - previous.cpu) / Double(time - previous.time)
        }
    }

    private var previous: [pid_t: Counter] = [:]

    mutating func sample() -> [AppLoad] {
        let applications =
            Thread.isMainThread
                ? MainActor.assumeIsolated { Self.applications() }
                : DispatchQueue.main.sync { Self.applications() }
        var current: [pid_t: Counter] = [:]
        var loads: [AppLoad] = []
        for (pid, name) in applications {
            guard let counter = Self.counter(pid) else { continue }
            current[pid] = counter
            guard let last = previous[pid], let percent = counter.percent(since: last) else { continue }
            loads.append(AppLoad(name: name, cpuPercent: percent))
        }
        previous = current
        loads.sort { $0.cpuPercent > $1.cpuPercent }
        return Array(loads.prefix(5))
    }

    @MainActor
    private static func applications() -> [(pid_t, String)] {
        NSWorkspace.shared.runningApplications.compactMap { app in
            guard app.activationPolicy == .regular, !app.isTerminated, app.processIdentifier > 0,
                  let name = app.localizedName, !name.isEmpty
            else { return nil }
            return (app.processIdentifier, name)
        }
    }

    private static func counter(_ pid: pid_t) -> Counter? {
        var usage = rusage_info_v4()
        let status = withUnsafeMutablePointer(to: &usage) { pointer in
            pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
            }
        }
        guard status == 0, usage.ri_proc_start_abstime > 0 else { return nil }
        return Counter(
            start: usage.ri_proc_start_abstime, cpu: usage.ri_user_time + usage.ri_system_time,
            time: mach_absolute_time()
        )
    }
}
