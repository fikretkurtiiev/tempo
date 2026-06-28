import SwiftUI

struct DashboardView: View {
    @Environment(DashboardViewModel.self) private var viewModel

    var body: some View {
        @Bindable var vm = viewModel

        VStack(alignment: .leading, spacing: 20) {
            Text("Dashboard")
                .font(.title2.bold())

            HStack(spacing: 16) {
                DatePicker(
                    "From",
                    selection: $vm.startDate,
                    in: viewModel.minSelectableDate...viewModel.endDate,
                    displayedComponents: .date
                )
                .labelsHidden()

                Text("→")
                    .foregroundStyle(.secondary)

                DatePicker(
                    "To",
                    selection: $vm.endDate,
                    in: viewModel.startDate...Date(),
                    displayedComponents: .date
                )
                .labelsHidden()

                Spacer()

                Button("Refresh") { Task { await viewModel.loadTotals() } }
                    .buttonStyle(.bordered)

                Button("Export CSV") { viewModel.exportCSV() }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.dailyTotals.isEmpty)
            }

            if viewModel.isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 200)
            } else if let error = viewModel.errorMessage {
                Text(error)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, minHeight: 200)
            } else {
                DailyChartView(dailyTotals: viewModel.dailyTotals)

                HStack(spacing: 32) {
                    stat(label: "Total", value: formatHours(viewModel.periodTotalHours))
                    stat(label: "Daily Avg", value: formatHours(viewModel.dailyAverageHours))
                    stat(label: "Days Tracked", value: "\(viewModel.dailyTotals.count)")
                }
            }

            Spacer()
        }
        .padding(24)
        .frame(minWidth: 520, minHeight: 400)
        .task { await viewModel.loadTotals() }
    }

    private func stat(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.bold())
        }
    }

    private func formatHours(_ hours: Double) -> String {
        let h = Int(hours)
        let m = Int((hours - Double(h)) * 60)
        return String(format: "%dh %02dm", h, m)
    }
}
