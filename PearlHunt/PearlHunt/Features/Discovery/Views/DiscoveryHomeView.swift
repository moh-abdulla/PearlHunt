import SwiftUI

/// F1 · Discovery Search & Location Map — Jassim Thamer
/// The Discover tab: greeting, category chips, "Featured today", "Recommended for you",
/// "Near you", "This weekend" and "Popular this week".
/// Pull down to refresh; loading, error and empty states follow the Figma.
struct DiscoveryHomeView: View {
    @Environment(SessionStore.self) private var session
    @Environment(DiscoveryStore.self) private var store
    /// Only used for the bell's red dot, so it shows when something is actually unread.
    @State private var notifications = NotificationsStore()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.m) {
                    header
                        .padding(.horizontal, PHSpacing.l)

                    if store.phase == .failed {
                        failedState
                    } else if store.listings.isEmpty || store.phase != .loaded {
                        // Wait for sessions, saved activities and ratings too, so sections don't jump.
                        LoadingCards()
                            .padding(.horizontal, PHSpacing.l)
                    } else {
                        content
                    }
                }
                .padding(.bottom, PHSpacing.xl)
            }
            .phScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .refreshable { await store.load(for: session.currentUser) }
            .task {
                if store.phase == .idle { await store.load(for: session.currentUser) }
            }
            .task(id: session.currentUser?.id) {
                if let uid = session.currentUser?.id { notifications.start(uid: uid) }
            }
            .navigationDestination(for: DiscoveryRoute.self) { $0.destination }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(greeting)
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)
                Text("Discover")
                    .font(.phDisplay)
                    .foregroundStyle(Color.phInk)
            }
            Spacer()
            HStack(spacing: PHSpacing.xs) {
                // Saved activities are always one tap away here, not only inside "Recommended for you".
                NavigationLink(value: DiscoveryRoute.saved) {
                    CircleIconButton(systemImage: store.savedIds.isEmpty ? "heart" : "heart.fill", label: "Saved activities")
                }
                NavigationLink(value: DiscoveryRoute.bookings) {
                    CircleIconButton(systemImage: "calendar", label: "My bookings")
                }
                NavigationLink(value: DiscoveryRoute.search(nil, opensFilters: false)) {
                    CircleIconButton(systemImage: "magnifyingglass", label: "Search")
                }
                NavigationLink(value: DiscoveryRoute.notifications) {
                    CircleIconButton(systemImage: "bell",
                                     label: notifications.unreadCount > 0 ? "Notifications, \(notifications.unreadCount) new" : "Notifications",
                                     showsBadge: notifications.unreadCount > 0)
                }
            }
            .buttonStyle(.plain)
        }
        .padding(.top, PHSpacing.s)
    }

    /// "Good evening, Sara"
    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        let part = hour < 12 ? "Good morning" : (hour < 17 ? "Good afternoon" : "Good evening")
        guard let name = session.currentUser?.fullName.split(separator: " ").first else { return part }
        return "\(part), \(name)"
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: PHSpacing.m) {
            categoryChips

            if let featured = store.featured {
                NavigationLink(value: DiscoveryRoute.detail(featured.id ?? "")) {
                    FeaturedActivityCard(listing: featured)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, PHSpacing.l)
            }

            RecommendedCard()
                .padding(.horizontal, PHSpacing.l)

            // F10: free community events from hosts (beach clean-ups, meetups…).
            NavigationLink {
                CommunityEventsCalendarView()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "calendar.badge.plus")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Color.phBrand)
                        .frame(width: 48, height: 48)
                        .background(Color.phBrandTint, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Community events").font(.phHeadline).foregroundStyle(Color.phInk)
                        Text("Free events from local hosts · join in").font(.phFootnote).foregroundStyle(Color.phInk2)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color.phInk3)
                }
                .padding(PHSpacing.m)
                .phCard(padding: 0)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, PHSpacing.l)

            if !nearbyItems.isEmpty {
                ActivityCarousel(title: "Near you", systemImage: "location", items: nearbyItems)
            }

            if !weekendItems.isEmpty {
                ActivityCarousel(title: "This weekend", systemImage: "calendar", items: weekendItems)
            }

            HStack {
                Text("Popular this week")
                    .font(.phHeadline)
                    .foregroundStyle(Color.phInk)
                Spacer()
                NavigationLink("See all", value: DiscoveryRoute.category(nil))
                    .font(.phSubhead)
                    .foregroundStyle(Color.phBrand)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .padding(.horizontal, PHSpacing.l)
            .padding(.top, PHSpacing.xs)

            // One card per row on iPhone; two side by side when there's room (iPad).
            let booked = store.bookedThisWeek
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: PHSpacing.m, alignment: .top)],
                      spacing: PHSpacing.m) {
                ForEach(store.popular) { listing in
                    NavigationLink(value: DiscoveryRoute.detail(listing.id ?? "")) {
                        PopularActivityCard(listing: listing, isSaved: store.isSaved(listing),
                                            bookedThisWeek: booked[listing.id ?? ""] ?? 0) {
                            Task { await store.toggleSaved(listing) }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, PHSpacing.l)
        }
    }

    private var nearbyItems: [ActivityCarousel.Item] {
        store.nearby.map { listing in
            ActivityCarousel.Item(listing: listing,
                                  detail: store.distance(to: listing).map { "\(distanceText($0)) away" } ?? listing.area)
        }
    }

    private var weekendItems: [ActivityCarousel.Item] {
        store.thisWeekend.map { entry in
            ActivityCarousel.Item(listing: entry.listing,
                                  detail: "\(entry.start.formatted(.dateTime.weekday(.abbreviated))) \(ProviderDateFormat.time(entry.start))")
        }
    }

    /// "All" is selected here; every other chip opens its category list.
    private var categoryChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: PHSpacing.xs) {
                ChipView("All", isSelected: true) {}
                ForEach(DiscoverCategory.allCases) { category in
                    NavigationLink(value: DiscoveryRoute.category(category)) {
                        Text(category.rawValue)
                            .font(.phCallout)
                            .foregroundStyle(Color.phInk)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 44)
                            .background(Color.phSurface, in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.phLine, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, PHSpacing.l)
        }
        .scrollClipDisabled()
    }

    private var failedState: some View {
        VStack(spacing: PHSpacing.s) {
            Image(systemName: "wifi.slash")
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(Color.phBrand)
                .frame(width: 96, height: 96)
                .background(Color.phBrandTint, in: Circle())
            Text("Couldn't load activities")
                .font(.phTitle2)
                .foregroundStyle(Color.phInk)
            Text("Check your internet connection and try again.")
                .font(.phSubhead)
                .foregroundStyle(Color.phInk2)
                .multilineTextAlignment(.center)
            PHButton("Retry") {
                Task { await store.load(for: session.currentUser) }
            }
            .frame(maxWidth: 200)
            .padding(.top, PHSpacing.xs)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 140)
        .padding(.horizontal, PHSpacing.l)
    }
}

/// "Recommended for you": three activities picked from the categories the explorer saves most.
struct RecommendedCard: View {
    @Environment(DiscoveryStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: PHSpacing.s) {
            VStack(alignment: .leading, spacing: 4) {
                Label("Recommended for you", systemImage: "rosette")
                    .font(.phHeadline)
                    .foregroundStyle(Color.phInk)
                Text(reason)
                    .font(.phFootnote)
                    .foregroundStyle(Color.phInk2)
            }

            HStack(alignment: .top, spacing: PHSpacing.s) {
                ForEach(store.recommended) { listing in
                    NavigationLink(value: DiscoveryRoute.detail(listing.id ?? "")) {
                        RecommendedTile(listing: listing)
                    }
                    .buttonStyle(.plain)
                }
            }

            if !store.savedIds.isEmpty {
                NavigationLink(value: DiscoveryRoute.saved) {
                    Label("View saved activities (\(store.savedIds.count))", systemImage: "heart")
                        .font(.system(.footnote, design: .rounded, weight: .semibold))
                        .foregroundStyle(Color.phBrand)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
            }
        }
        .padding(PHSpacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.phBrandTint, in: RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
    }

    private var reason: String {
        let favourites = store.favouriteCategories.prefix(2).map(\.rawValue)
        switch favourites.count {
        case 0: return "Top-rated activities explorers love right now"
        case 1: return "Because you saved \(store.savedListings.count) activities and like \(favourites[0])"
        default: return "Because you saved \(store.savedListings.count) activities and like \(favourites[0]) & \(favourites[1])"
        }
    }
}

/// One small tile inside "Recommended for you".
struct RecommendedTile: View {
    let listing: Listing

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ListingBannerArea(listing: listing, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: PHRadius.s, style: .continuous))
            Text(listing.title)
                .font(.phCaption)
                .foregroundStyle(Color.phInk)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Grey placeholder cards shown while activities load.
struct LoadingCards: View {
    @State private var isPulsing = false

    var body: some View {
        VStack(spacing: PHSpacing.m) {
            ForEach(0..<2, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 10) {
                    Rectangle().fill(Color.phSand).frame(height: 150)
                    VStack(alignment: .leading, spacing: 8) {
                        Capsule().fill(Color.phSand).frame(width: 210, height: 12)
                        Capsule().fill(Color.phSand).frame(width: 150, height: 12)
                        Capsule().fill(Color.phSand).frame(width: 90, height: 12)
                    }
                    .padding([.horizontal, .bottom], PHSpacing.m)
                }
                .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
                .clipShape(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous).strokeBorder(Color.phLine))
            }
        }
        .opacity(isPulsing ? 0.55 : 1)
        .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: isPulsing)
        .onAppear { isPulsing = true }
        .accessibilityLabel("Loading activities")
    }
}

#Preview {
    DiscoveryHomeView()
        .environment(SessionStore())
        .environment(DiscoveryStore())
        .environment(ReviewsStore())
}
