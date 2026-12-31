import SwiftUI

/// F5 · Live username check — Hadi Abbas
/// Tells people while they type whether a username is free or taken.
/// Careful with Firebase reads: it waits until typing stops (0.5 s), skips names that break the
/// rules, skips the person's own current username, and remembers answers it already has.
/// It only reads `usernames/{name}`, so nothing is saved.
@MainActor
@Observable
final class UsernameAvailability {
    enum Status: Equatable {
        case idle           // nothing to show (empty, invalid, or your own username)
        case checking
        case available
        case taken
        case unknown        // couldn't check (e.g. no internet) — it's checked again on save
    }

    private(set) var state: Status = .idle
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var cache: [String: Bool] = [:]   // name → available

    /// Call whenever the username text changes. `current` = the username this account already has.
    func check(_ rawName: String, current: String? = nil, uid: String? = nil) {
        task?.cancel()
        let name = UsernameService.normalize(rawName)
        guard UsernameService.isValid(name), name != (current ?? "") else {
            state = .idle
            return
        }
        if let known = cache[name] {
            state = known ? .available : .taken
            return
        }
        state = .checking
        task = Task {
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            do {
                let available = try await UsernameService().isAvailable(name, for: uid)
                guard !Task.isCancelled else { return }
                cache[name] = available
                state = available ? .available : .taken
            } catch {
                guard !Task.isCancelled else { return }
                state = .unknown
            }
        }
    }

    /// After saving fails because someone just took it.
    func markTaken(_ rawName: String) {
        let name = UsernameService.normalize(rawName)
        cache[name] = false
        state = .taken
    }
}

/// The small line under the username field: "Checking…", "✓ @name is available" or "✗ taken".
struct UsernameAvailabilityLabel: View {
    let state: UsernameAvailability.Status
    let name: String

    var body: some View {
        Group {
            switch state {
            case .checking:
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text("Checking @\(name)…")
                }
                .foregroundStyle(Color.phInk2)
            case .available:
                Label("@\(name) is available", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Color.phSuccess)
            case .taken:
                Label("@\(name) is already taken", systemImage: "xmark.circle.fill")
                    .foregroundStyle(Color.phBrand)
            case .unknown:
                Label("Couldn't check right now. We'll check again when you continue.", systemImage: "wifi.exclamationmark")
                    .foregroundStyle(Color.phInk2)
            case .idle:
                EmptyView()
            }
        }
        .font(.phCaption)
        .accessibilityElement(children: .combine)
        .animation(.easeInOut(duration: 0.15), value: state)
    }
}
