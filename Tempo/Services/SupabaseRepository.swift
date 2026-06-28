import Foundation
import Supabase

@Observable
@MainActor
final class SupabaseRepository {
    private let client: SupabaseClient

    init(client: SupabaseClient) {
        self.client = client
    }

    func insertOpenEntry(userId: UUID, startedAt: Date, entryDate: String) async throws -> TimeEntry {
        let payload = NewTimeEntry(userId: userId, startedAt: startedAt, entryDate: entryDate)
        return try await client
            .from("time_entries")
            .insert(payload)
            .select()
            .single()
            .execute()
            .value
    }

    func closeEntry(id: UUID, endedAt: Date) async throws {
        try await client
            .from("time_entries")
            .update(CloseTimeEntry(endedAt: endedAt))
            .eq("id", value: id.uuidString)
            .execute()
    }

    func fetchDailyTotals(from startDate: String, to endDate: String) async throws -> [DailyTotal] {
        try await client
            .from("daily_totals")
            .select()
            .gte("entry_date", value: startDate)
            .lte("entry_date", value: endDate)
            .order("entry_date")
            .execute()
            .value
    }
}
