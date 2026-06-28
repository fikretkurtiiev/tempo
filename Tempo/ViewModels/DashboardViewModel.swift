import Foundation
import AppKit
import UniformTypeIdentifiers

@Observable
@MainActor
final class DashboardViewModel {
    private let repository: SupabaseRepository

    private(set) var dailyTotals: [DailyTotal] = []
    private(set) var isLoading = false
    private(set) var errorMessage: String?

    var startDate: Date {
        didSet { Task { await loadTotals() } }
    }
    var endDate: Date {
        didSet { Task { await loadTotals() } }
    }

    var periodTotalHours: Double {
        dailyTotals.reduce(0.0) { $0 + $1.hours }
    }

    var dailyAverageHours: Double {
        guard !dailyTotals.isEmpty else { return 0 }
        return periodTotalHours / Double(dailyTotals.count)
    }

    var minSelectableDate: Date {
        Calendar.current.date(byAdding: .month, value: -6, to: Date()) ?? Date()
    }

    init(repository: SupabaseRepository) {
        self.repository = repository
        let calendar = Calendar.current
        let now = Date()
        self.endDate = now
        self.startDate = calendar.date(
            from: calendar.dateComponents([.year, .month], from: now)
        ) ?? now
    }

    func exportCSV() {
        let header = "Date,Hours,Minutes,Total Seconds\n"
        let rows = dailyTotals.map { total -> String in
            let h = total.totalSeconds / 3600
            let m = (total.totalSeconds % 3600) / 60
            let hoursDecimal = String(format: "%.4f", total.hours)
            return "\(total.entryDate),\(hoursDecimal),\(h * 60 + m),\(total.totalSeconds)"
        }
        let csv = header + rows.joined(separator: "\n")

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "tempo-export-\(exportFileName()).csv"
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let url = panel.url else { return }
        try? csv.write(to: url, atomically: true, encoding: .utf8)
    }

    private func exportFileName() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return "\(f.string(from: startDate))_\(f.string(from: endDate))"
    }

    func loadTotals() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = .current

        do {
            dailyTotals = try await repository.fetchDailyTotals(
                from: f.string(from: startDate),
                to: f.string(from: endDate)
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
