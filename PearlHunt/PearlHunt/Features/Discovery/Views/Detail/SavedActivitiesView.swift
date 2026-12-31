import SwiftUI

/// Saved: the activities the explorer tapped the heart on. Saved events from
/// Community Events will show in the Events tab once that feature is merged.
struct SavedActivitiesView: View {
    enum Section: String, CaseIterable {
        case activities = "Activities"
        case events = "Events"
    }

    @Environment(DiscoveryStore.self) private var store
    @State private var section: Section = .activities

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                Picker("Saved", selection: $section) {
                    ForEach(Section.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)

                switch section {
                case .activities: activities
                case .events:
                    EmptyStateView(systemImage: "calendar.badge.plus", title: "No saved events yet",
                                   message: "Community events you save will show up here.")
                }
            }
            .padding(.horizontal, PHSpacing.l)
            .padding(.bottom, PHSpacing.xl)
        }
        .phScreenBackground()
        .navigationTitle("Saved")
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar(.hidden, for: .tabBar)
    }

    @ViewBuilder
    private var activities: some View {
        let saved = store.savedListings
        if saved.isEmpty {
            EmptyStateView(systemImage: "heart", title: "No saved activities yet",
                           message: "Tap the heart on any activity to save it here.")
        } else {
            Text("\(saved.count) saved • you'll get an alert if a saved activity adds new dates or drops in price.")
                .font(.phFootnote)
                .foregroundStyle(Color.phInk2)
        }

        ForEach(saved) { listing in
            if let id = listing.id {
                NavigationLink(value: DiscoveryRoute.detail(id)) {
                    ActivityRow(listing: listing, distance: store.distance(to: listing), trailing: AnyView(
                        HeartButton(isSaved: true) {
                            Task { await store.toggleSaved(listing) }
                        }
                    ))
                }
                .buttonStyle(.plain)
            }
        }

        Label("Tap the heart on any activity to save it here.", systemImage: "heart")
            .font(.phFootnote)
            .foregroundStyle(Color.phInk2)
            .padding(PHSpacing.s)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.phSand, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous)
                    .strokeBorder(Color.phLine, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            )
    }
}
