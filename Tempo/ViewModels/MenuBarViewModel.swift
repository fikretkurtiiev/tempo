import Foundation

@Observable
@MainActor
final class MenuBarViewModel {
    private let timerEngine: TimerEngine
    private let repository: SupabaseRepository
    private let authManager: AuthManager
    private let appSettings: AppSettings

    private(set) var todayTotal: TimeInterval = 0
    private(set) var actionError: String?

    init(
        timerEngine: TimerEngine,
        repository: SupabaseRepository,
        authManager: AuthManager,
        appSettings: AppSettings
    ) {
        self.timerEngine = timerEngine
        self.repository = repository
        self.authManager = authManager
        self.appSettings = appSettings
    }

    func toggleTracking() async {
        actionError = nil
        guard let userId = authManager.currentUserId else { return }
        do {
            if timerEngine.isTracking {
                try await timerEngine.stop()
                await loadTodayTotal()
            } else {
                try await timerEngine.start(
                    userId: userId,
                    breakIntervalSeconds: appSettings.breakIntervalSeconds
                )
            }
        } catch {
            actionError = error.localizedDescription
        }
    }

    func loadTodayTotal() async {
        let today = localDateString(from: Date())
        do {
            let totals = try await repository.fetchDailyTotals(from: today, to: today)
            todayTotal = TimeInterval(totals.first?.totalSeconds ?? 0)
        } catch {}
    }

    private func localDateString(from date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = .current
        return f.string(from: date)
    }
}
