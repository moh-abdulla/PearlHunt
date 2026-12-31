import SwiftUI

/// A category list such as "Pottery · 12 activities". The chips switch category in place;
/// more rows load as the explorer scrolls to the end.
struct CategoryListView: View {
    @Environment(DiscoveryStore.self) private var store
    @State private var category: DiscoverCategory?
    @State private var visibleCount = Self.pageSize
    @State private var isLoadingMore = false

    private static let pageSize = 8

    init(initialCategory: DiscoverCategory?) {
        _category = State(initialValue: initialCategory)
    }

    private var results: [Listing] { store.listings(in: category) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.s) {
                CategoryChipRow(categories: DiscoverCategory.allCases, selected: category) { chip in
                    withAnimation(.snappy) {
                        category = chip
                        visibleCount = Self.pageSize
                    }
                }
                .padding(.bottom, PHSpacing.xxs)

                if results.isEmpty {
                    emptyState
                } else {
                    LazyVStack(spacing: PHSpacing.s) {
                        ForEach(results.prefix(visibleCount)) { listing in
                            NavigationLink(value: DiscoveryRoute.detail(listing.id ?? "")) {
                                ActivityRow(listing: listing, distance: store.distance(to: listing))
                            }
                            .buttonStyle(.plain)
                            .onAppear {
                                if listing.id == results.prefix(visibleCount).last?.id { loadMore() }
                            }
                        }
                        if isLoadingMore {
                            Label("Loading more…", systemImage: "arrow.triangle.2.circlepath")
                                .font(.phFootnote)
                                .foregroundStyle(Color.phInk2)
                                .padding(.vertical, PHSpacing.xs)
                        }
                    }
                    .padding(.horizontal, PHSpacing.l)
                }
            }
            .padding(.bottom, PHSpacing.xl)
        }
        .phScreenBackground()
        .navigationTitle(category?.rawValue ?? "All activities")
        .navigationSubtitle(results.count == 1 ? "1 activity" : "\(results.count) activities")
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: DiscoveryRoute.search(category, opensFilters: true)) {
                    Image(systemName: "slider.horizontal.3")
                }
                .accessibilityLabel("Filters")
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: PHSpacing.s) {
            Image(systemName: (category?.representative ?? .artsAndCrafts).symbol)
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(Color.phInk2)
                .frame(width: 96, height: 96)
                .background(Color.phSand, in: Circle())
            Text("No activities in this category yet")
                .font(.phTitle2)
                .foregroundStyle(Color.phInk)
                .multilineTextAlignment(.center)
            Text("Try another category or check back soon — new workshops are added every week.")
                .font(.phSubhead)
                .foregroundStyle(Color.phInk2)
                .multilineTextAlignment(.center)
            PHButton("Browse all activities", kind: .secondary) {
                withAnimation(.snappy) { category = nil }
            }
            .frame(maxWidth: 240)
            .padding(.top, PHSpacing.xs)
        }
        .padding(.horizontal, PHSpacing.xl)
        .padding(.top, 100)
        .frame(maxWidth: .infinity)
    }

    /// Shows the next page of rows with a short "Loading more…" moment.
    private func loadMore() {
        guard visibleCount < results.count, !isLoadingMore else { return }
        isLoadingMore = true
        Task {
            try? await Task.sleep(for: .milliseconds(500))
            visibleCount += Self.pageSize
            isLoadingMore = false
        }
    }
}
