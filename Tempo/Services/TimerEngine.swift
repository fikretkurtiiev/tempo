import Foundation
import AppKit

@Observable
@MainActor
final class TimerEngine {
    private(set) var isTracking = false
    private(set) var startedAt: Date?
    private(set) var currentEntryId: UUID?

    private let repository: SupabaseRepository
    private let notificationManager: NotificationManager

    private var midnightTask: Task<Void, Never>?

    private let recoveryIdKey = "activeEntryId"
    private let recoveryStartKey = "activeEntryStartedAt"

    init(repository: SupabaseRepository, notificationManager: NotificationManager) {
        self.repository = repository
        self.notificationManager = notificationManager
        setupWakeObserver()
        Task { [weak self] in await self?.recoverSession() }
    }

    func start(userId: UUID, breakIntervalSeconds: TimeInterval) async throws {
        let now = Date()
        let entry = try await repository.insertOpenEntry(
            userId: userId,
            startedAt: now,
            entryDate: localDateString(from: now)
        )
        isTracking = true
        startedAt = now
        currentEntryId = entry.id
        persistRecovery(entryId: entry.id, startedAt: now)
        scheduleMidnightClose()
        notificationManager.scheduleBreakNotification(intervalSeconds: breakIntervalSeconds)
    }

    func stop() async throws {
        guard let entryId = currentEntryId else { return }
        let now = Date()
        try await repository.closeEntry(id: entryId, endedAt: now)
        markStopped()
        notificationManager.cancelBreakNotification()
    }

    // MARK: - Private

    private func setupWakeObserver() {
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in await self?.handleWake() }
        }
    }

    private func handleWake() async {
        guard isTracking, let entryStart = startedAt, let entryId = currentEntryId else { return }
        let calendar = Calendar.current
        guard calendar.startOfDay(for: entryStart) < calendar.startOfDay(for: Date()) else { return }
        await forceClose(entryId: entryId, at: endOfDay(for: entryStart))
    }

    private func scheduleMidnightClose() {
        midnightTask?.cancel()
        midnightTask = Task { [weak self] in
            guard let midnight = Calendar.current.nextDate(
                after: Date(),
                matching: DateComponents(hour: 0, minute: 0, second: 0),
                matchingPolicy: .nextTime
            ) else { return }
            let delay = midnight.timeIntervalSinceNow
            guard delay > 0 else { return }
            do {
                try await Task.sleep(for: .seconds(delay))
            } catch {
                return
            }
            await self?.handleMidnight(at: midnight)
        }
    }

    private func handleMidnight(at boundary: Date) async {
        guard isTracking, let entryId = currentEntryId else { return }
        await forceClose(entryId: entryId, at: boundary)
    }

    private func forceClose(entryId: UUID, at date: Date) async {
        do { try await repository.closeEntry(id: entryId, endedAt: date) } catch { return }
        markStopped()
        notificationManager.cancelBreakNotification()
    }

    private func markStopped() {
        isTracking = false
        startedAt = nil
        currentEntryId = nil
        midnightTask?.cancel()
        midnightTask = nil
        clearRecovery()
    }

    private func recoverSession() async {
        guard
            let idString = UserDefaults.standard.string(forKey: recoveryIdKey),
            let entryId = UUID(uuidString: idString),
            let startInterval = UserDefaults.standard.object(forKey: recoveryStartKey) as? TimeInterval
        else { return }

        let recoveredStart = Date(timeIntervalSince1970: startInterval)
        let calendar = Calendar.current

        if calendar.startOfDay(for: recoveredStart) < calendar.startOfDay(for: Date()) {
            await forceClose(entryId: entryId, at: endOfDay(for: recoveredStart))
        } else {
            isTracking = true
            startedAt = recoveredStart
            currentEntryId = entryId
            scheduleMidnightClose()
        }
    }

    private func persistRecovery(entryId: UUID, startedAt: Date) {
        UserDefaults.standard.set(entryId.uuidString, forKey: recoveryIdKey)
        UserDefaults.standard.set(startedAt.timeIntervalSince1970, forKey: recoveryStartKey)
    }

    private func clearRecovery() {
        UserDefaults.standard.removeObject(forKey: recoveryIdKey)
        UserDefaults.standard.removeObject(forKey: recoveryStartKey)
    }

    private func localDateString(from date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = .current
        return f.string(from: date)
    }

    private func endOfDay(for date: Date) -> Date {
        let calendar = Calendar.current
        var comps = calendar.dateComponents([.year, .month, .day], from: date)
        comps.hour = 23; comps.minute = 59; comps.second = 59
        return calendar.date(from: comps) ?? date
    }
}
