import SwiftUI

/// F2 · Provider Listing & Event Calendar — Jassim Thamer
/// Provider Dashboard: two counters, the Create listing button and every listing with its status.
struct ProviderListingsHomeView: View {
    @Environment(SessionStore.self) private var session
    @Environment(ProviderStore.self) private var store

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.m) {
                    header

                    if let message = store.errorMessage {
                        MessageBanner(text: message, style: .info)
                    }

                    // F9: the admin's decision arrives live while the dashboard is open.
                    if let notice = store.statusNotice {
                        Button {
                            store.statusNotice = nil
                        } label: {
                            MessageBanner(text: notice.text, style: notice.approved ? .success : .error)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Dismisses the message")
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    HStack(spacing: PHSpacing.s) {
                        StatTile(value: "\(store.visibleListings.count)", label: "listings")
                        StatTile(value: "\(store.bookingsThisWeek)", label: "bookings this week", highlighted: true)
                    }
                    .redacted(reason: store.hasLoaded ? [] : .placeholder)

                    NavigationLink(value: ProviderRoute.newListing) {
                        Text("+ Create listing")
                            .font(.phButton)
                            .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(PHButtonStyle(kind: .primary))

                    Text("My listings")
                        .phOverline()
                        .padding(.top, PHSpacing.xxs)

                    if !store.hasLoaded {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .padding(.top, PHSpacing.xl)
                    } else if store.visibleListings.isEmpty {
                        EmptyStateView(systemImage: "square.grid.2x2",
                                       title: "No listings yet",
                                       message: "Create your first listing and it will show up here once it's sent for review.")
                    } else {
                        ForEach(store.visibleListings) { listing in
                            if let id = listing.id {
                                // Rejected listings open the fix-and-resubmit screen; the rest open Manage listing.
                                NavigationLink(value: listing.status == .rejected ? ProviderRoute.rejectedListing(id)
                                                                                  : ProviderRoute.manageListing(id)) {
                                    ListingRow(listing: listing)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if !store.archivedListings.isEmpty {
                        ArchivedListingsSection()
                    }
                }
                .padding(.horizontal, PHSpacing.l)
                .padding(.bottom, PHSpacing.xl)
            }
            .phScreenBackground()
            .animation(.snappy, value: store.statusNotice)
            .task(id: store.statusNotice) {
                // Hide the admin decision message after a few seconds.
                guard store.statusNotice != nil else { return }
                try? await Task.sleep(for: .seconds(8))
                store.statusNotice = nil
            }
            .toolbar(.hidden, for: .navigationBar)
            .refreshable { await store.load(for: session.currentUser) }
            .task {
                if !store.hasLoaded { await store.load(for: session.currentUser) }
            }
            .navigationDestination(for: ProviderRoute.self) { route in
                route.destination
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(store.providerName)
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)
                Text("Dashboard")
                    .font(.phDisplay)
                    .foregroundStyle(Color.phInk)
            }
            Spacer()
            NavigationLink(value: ProviderRoute.messages) {
                Image(systemName: "envelope")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(Color.phInk)
                    .frame(width: 44, height: 44)
                    .background(Color.phSurface, in: Circle())
                    .overlay(Circle().strokeBorder(Color.phLine))
                    .overlay(alignment: .topTrailing) {
                        // F6: the red dot only shows when there are unread messages.
                        UnreadMessagesDot()
                            .offset(x: -8, y: 8)
                    }
            }
            .accessibilityLabel("Messages")
        }
        .padding(.top, PHSpacing.s)
    }
}

/// Every screen a provider can push onto a navigation stack.
enum ProviderRoute: Hashable {
    case messages
    case newListing
    case manageListing(String)
    case editListing(String, fixItemId: String?)
    case rejectedListing(String)
    case session(String)
    case listingSlots(String)

    @ViewBuilder
    var destination: some View {
        switch self {
        case .newListing:
            NewListingView()
        case .manageListing(let id):
            ManageListingView(listingId: id)
        case .editListing(let id, let fixItemId):
            EditListingView(listingId: id, fixItemId: fixItemId)
        case .rejectedListing(let id):
            RejectedListingView(listingId: id)
        case .session(let id):
            SessionDetailView(slotId: id)
        case .listingSlots(let id):
            ListingSlotsView(listingId: id)
        case .messages:
            // F6 (Hadi): the provider's chats — questions from Explorers about their activities.
            // MessagesListView uses this Dashboard's NavigationStack, so it has no stack of its own.
            MessagesListView()
                .navigationTitle("Messages")
        }
    }
}

#Preview {
    ProviderListingsHomeView()
        .environment(SessionStore())
        .environment(ProviderStore())
}

/// "Archived": listings the provider hid, each with Restore (sends it back for review).
struct ArchivedListingsSection: View {
    @Environment(ProviderStore.self) private var store
    @State private var restoringId: String?
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: PHSpacing.s) {
            Text("Archived")
                .phOverline()
                .padding(.top, PHSpacing.s)
            ForEach(store.archivedListings) { listing in
                HStack(spacing: PHSpacing.s) {
                    ListingThumbnail(category: listing.categoryKind, photoURL: listing.photoURLs.first, size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(listing.title)
                            .font(.phHeadline)
                            .foregroundStyle(Color.phInk)
                            .lineLimit(1)
                        Text("Hidden from Explorers")
                            .font(.phFootnote)
                            .foregroundStyle(Color.phInk2)
                    }
                    Spacer()
                    PHButton("Restore", kind: .secondary, isLoading: restoringId == listing.id) {
                        Task { await restore(listing) }
                    }
                    .frame(width: 112)
                }
                .phCard(padding: PHSpacing.s)
            }
            Text("Restoring sends the listing to an admin, who makes it live again.")
                .font(.phFootnote)
                .foregroundStyle(Color.phInk2)
            if let errorMessage {
                MessageBanner(text: errorMessage)
            }
        }
    }

    private func restore(_ listing: Listing) async {
        restoringId = listing.id
        defer { restoringId = nil }
        do {
            try await store.restore(listing)
            errorMessage = nil
        } catch {
            errorMessage = "Couldn't restore the listing. \(error.localizedDescription)"
        }
    }
}
