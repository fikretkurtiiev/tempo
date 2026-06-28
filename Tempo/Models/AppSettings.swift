import Foundation

@Observable
@MainActor
final class AppSettings {
    private(set) var breakIntervalMinutes: Int
    private(set) var lastDashboardRange: String

    init() {
        let defaults = UserDefaults.standard
        let stored = defaults.integer(forKey: "breakIntervalMinutes")
        breakIntervalMinutes = stored > 0 ? stored : 60
        lastDashboardRange = defaults.string(forKey: "lastDashboardRange") ?? "month"
    }

    func setBreakInterval(_ minutes: Int) {
        breakIntervalMinutes = max(1, minutes)
        UserDefaults.standard.set(breakIntervalMinutes, forKey: "breakIntervalMinutes")
    }

    func setLastDashboardRange(_ range: String) {
        lastDashboardRange = range
        UserDefaults.standard.set(range, forKey: "lastDashboardRange")
    }

    var breakIntervalSeconds: TimeInterval {
        TimeInterval(breakIntervalMinutes * 60)
    }
}
