import Foundation

struct TimeEntry: Codable, Identifiable, Sendable {
    let id: UUID
    let userId: UUID
    let startedAt: Date
    var endedAt: Date?
    let entryDate: String
    let createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case startedAt = "started_at"
        case endedAt = "ended_at"
        case entryDate = "entry_date"
        case createdAt = "created_at"
    }
}

struct DailyTotal: Codable, Sendable {
    let entryDate: String
    let totalSeconds: Int

    enum CodingKeys: String, CodingKey {
        case entryDate = "entry_date"
        case totalSeconds = "total_seconds"
    }

    var hours: Double { Double(totalSeconds) / 3600.0 }

    var date: Date? {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.date(from: entryDate)
    }
}

struct NewTimeEntry: Encodable, Sendable {
    let userId: UUID
    let startedAt: Date
    let entryDate: String

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case startedAt = "started_at"
        case entryDate = "entry_date"
    }
}

struct CloseTimeEntry: Encodable, Sendable {
    let endedAt: Date

    enum CodingKeys: String, CodingKey {
        case endedAt = "ended_at"
    }
}
