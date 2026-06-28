import SwiftUI
import Charts

struct DailyChartView: View {
    let dailyTotals: [DailyTotal]

    private var chartData: [(date: Date, hours: Double)] {
        dailyTotals.compactMap { total in
            guard let date = total.date else { return nil }
            return (date: date, hours: total.hours)
        }
    }

    var body: some View {
        if chartData.isEmpty {
            ContentUnavailableView(
                "No Data",
                systemImage: "clock",
                description: Text("No time entries in this period.")
            )
            .frame(height: 200)
        } else {
            Chart(chartData, id: \.date) { item in
                BarMark(
                    x: .value("Date", item.date, unit: .day),
                    y: .value("Hours", item.hours)
                )
                .foregroundStyle(Color.accentColor)
                .cornerRadius(3)
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: chartStride)) { _ in
                    AxisGridLine()
                    AxisTick()
                    AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                }
            }
            .chartYAxis {
                AxisMarks { value in
                    AxisGridLine()
                    AxisValueLabel { Text("\(value.as(Double.self).map { Int($0) } ?? 0)h") }
                }
            }
            .frame(height: 200)
        }
    }

    private var chartStride: Int {
        let count = chartData.count
        if count <= 7 { return 1 }
        if count <= 14 { return 2 }
        return 7
    }
}
