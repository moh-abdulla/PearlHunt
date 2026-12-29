import Foundation
import Observation

@MainActor
@Observable
final class F8EntryPickerViewModel {
    var entries: [HobbyEntry] = []
    var loading = true
    var failed = false

    func loadEntries(session: SessionStore) async {
        loading = true
        failed = false
        defer { loading = false }
        guard let uid = session.currentUser?.id else {
            entries = []
            return
        }
        do {
            entries = try await HobbyLogService().fetchEntries(userId: uid)
        } catch {
            failed = true
        }
    }
}
