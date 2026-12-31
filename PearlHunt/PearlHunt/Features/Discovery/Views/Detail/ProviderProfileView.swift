import SwiftUI

/// A provider's public profile: rating, reviews, number of activities, about text,
/// a Message button (F6) and their approved activities.
struct ProviderProfileView: View {
    let providerId: String

    @Environment(DiscoveryStore.self) private var store

    private var activities: [Listing] { store.listings(byProvider: providerId) }

    var body: some View {
        ScrollView {
            if let first = activities.first {
                VStack(alignment: .leading, spacing: PHSpacing.m) {
                    HStack(spacing: PHSpacing.m) {
                        ProviderAvatar(name: first.providerName, size: 72)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(first.providerName)
                                .font(.phTitle2)
                                .foregroundStyle(Color.phInk)
                            Label("Verified provider", systemImage: "checkmark.circle")
                                .font(.phFootnote)
                                .foregroundStyle(Color.phSuccess)
                            Label("\(first.area) • since \(sinceYear)", systemImage: "mappin.and.ellipse")
                                .font(.phFootnote)
                                .foregroundStyle(Color.phInk2)
                        }
                    }

                    HStack(spacing: PHSpacing.s) {
                        StatTile(value: averageRating, label: "Rating")
                        StatTile(value: "\(activities.reduce(0) { $0 + $1.reviewCount })", label: "Reviews")
                        StatTile(value: "\(activities.count)", label: activities.count == 1 ? "Activity" : "Activities")
                    }

                    Text(first.providerBio ?? "An activity provider on PearlHunt.")
                        .font(.system(.body, design: .rounded, weight: .medium))
                        .foregroundStyle(Color.phInk)

                    NavigationLink(value: DiscoveryRoute.messages) {
                        Text("Message")
                            .font(.phButton)
                            .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(PHButtonStyle(kind: .dark))

                    Text("Activities")
                        .font(.phHeadline)
                        .foregroundStyle(Color.phInk)

                    ForEach(activities) { listing in
                        if let id = listing.id {
                            NavigationLink(value: DiscoveryRoute.detail(id)) {
                                ActivityRow(listing: listing, distance: store.distance(to: listing))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, PHSpacing.l)
                .padding(.bottom, PHSpacing.xl)
            } else {
                EmptyStateView(systemImage: "person.crop.circle", title: "Provider not found", message: "")
            }
        }
        .phScreenBackground()
        .navigationTitle("Provider")
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            if let first = activities.first {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: "\(first.providerName) on PearlHunt") {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("Share provider")
                }
            }
        }
    }

    private var averageRating: String {
        let rated = activities.filter { $0.reviewCount > 0 }
        guard !rated.isEmpty else { return "–" }
        let total = rated.reduce(0.0) { $0 + $1.rating * Double($1.reviewCount) }
        let count = rated.reduce(0) { $0 + $1.reviewCount }
        return (total / Double(count)).formatted(.number.precision(.fractionLength(1)))
    }

    private var sinceYear: String {
        let earliest = activities.map(\.createdAt).min() ?? .now
        return String(Calendar.current.component(.year, from: earliest))
    }
}
