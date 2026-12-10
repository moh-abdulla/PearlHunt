import SwiftUI

/// Pick a time slot (opened from Book now). Open slots continue to Booking (F4);
/// a full slot is dashed and Continue becomes Join waitlist (F15).
struct ChooseSlotView: View {
    let listingId: String

    @Environment(DiscoveryStore.self) private var discovery
    @Environment(WaitlistStore.self) private var store

    @State private var slots: [ListingSlot] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var selectedId: String?
    @State private var people = 1
    @State private var showConfirm = false
    @State private var linePosition = 1
    @State private var isJoining = false
    @State private var showWaitlist = false

    private var listing: Listing? { discovery.listing(id: listingId) }
    private var selected: ListingSlot? { slots.first { $0.id == selectedId } }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.m) {
                    if let listing {
                        header(listing)
                    }
                    peopleStepper

                    Text("Choose a time")
                        .phOverline()
                    if isLoading {
                        ProgressView().frame(maxWidth: .infinity).padding(.vertical, PHSpacing.xl)
                    } else if slots.isEmpty {
                        EmptyStateView(systemImage: "calendar.badge.exclamationmark", title: "No upcoming sessions",
                                       message: "The provider hasn't published new dates yet.")
                    } else {
                        ForEach(slots) { slot in
                            SlotOptionRow(slot: slot, isSelected: slot.id == selectedId,
                                          isOnWaitlist: slot.id.flatMap { store.activeEntry(slotId: $0) } != nil)
                                .onTapGesture { selectedId = slot.id }
                        }
                    }

                    if let errorMessage {
                        MessageBanner(text: errorMessage)
                    }
                }
                .padding(.horizontal, PHSpacing.l)
                .padding(.vertical, PHSpacing.m)
            }

            if let selected {
                BottomActionBar { actions(for: selected) }
            }
        }
        .phScreenBackground()
        .navigationTitle("Pick a time")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .task { await loadSlots() }
        .phDialog(isPresented: $showConfirm) { confirmDialog }
        .navigationDestination(isPresented: $showWaitlist) {
            BookingsAndWaitlistView(initialTab: .waitlist)
        }
    }

    private func header(_ listing: Listing) -> some View {
        HStack(spacing: PHSpacing.s) {
            ListingThumbnail(category: listing.categoryKind, photoURL: listing.photoURLs.first, size: 52)
            VStack(alignment: .leading, spacing: 2) {
                Text(listing.title).font(.phHeadline).foregroundStyle(Color.phInk)
                Text("\(listing.priceText) per person • \(listing.providerName)")
                    .font(.phSubhead).foregroundStyle(Color.phInk2)
            }
        }
    }

    private var peopleStepper: some View {
        HStack {
            Text("People").font(.phHeadline).foregroundStyle(Color.phInk)
            Spacer()
            Stepper(value: $people, in: 1...max(1, listing?.maxGroupSize ?? 8)) {
                Text("\(people)").font(.phHeadline).monospacedDigit()
            }
            .fixedSize()
        }
        .phCard()
    }

    @ViewBuilder
    private func actions(for slot: ListingSlot) -> some View {
        if let entry = slot.id.flatMap({ store.activeEntry(slotId: $0) }) {
            MessageBanner(text: "You're \(store.position(of: entry).map { "#\($0)" } ?? "") on the waitlist for this time. We'll notify you if a spot opens.",
                          style: .info)
            PHButton("View my waitlist", kind: .secondary) { showWaitlist = true }
        } else if slot.spotsLeft < people {
            MessageBanner(text: slot.isFull
                          ? "This time is full. Join the waitlist and we'll notify you if a spot opens — you'll have 15 minutes to confirm."
                          : "Only \(slot.spotsLeft) left for \(people) people. Join the waitlist or pick another time.",
                          style: .info)
            PHButton("Join waitlist", systemImage: "person.badge.clock", isLoading: isJoining) {
                Task {
                    linePosition = await store.nextPosition(slotId: slot.id ?? "")
                    showConfirm = true
                }
            }
        } else {
            // Booking an open slot is F4's flow (Mohamed); it takes over from here.
            NavigationLink {
                PlaceholderContent(systemImage: "ticket").navigationTitle("Booking summary")
            } label: {
                Text("Continue").font(.phButton).frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(PHButtonStyle(kind: .primary))
        }
    }

    @ViewBuilder
    private var confirmDialog: some View {
        if let slot = selected, let listing {
            PHDialogCard(systemImage: "person.badge.clock", iconTint: .phWarning, iconBackground: .phWarningTint,
                         title: "Join the waitlist?",
                         message: "We'll save your place for this time.") {
                VStack(spacing: PHSpacing.xs) {
                    SummaryRow(label: "Activity", value: listing.title)
                    SummaryRow(label: "Date", value: ProviderDateFormat.weekdayDate(slot.startDate))
                    SummaryRow(label: "Time", value: ProviderDateFormat.timeRange(slot.startDate, slot.endDate))
                    SummaryRow(label: "People", value: "\(people)")
                    Divider()
                    SummaryRow(label: "Your place in line", value: "#\(linePosition)", emphasised: true)
                    Label("If a spot opens you'll get a notification and have 15 minutes to confirm, then it goes to the next person.",
                          systemImage: "timer")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk2)
                        .padding(.top, PHSpacing.xxs)
                }
                .padding(PHSpacing.s)
                .background(Color.phSand, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
            } buttons: {
                PHButton("Join waitlist", isLoading: isJoining) { join(slot, listing: listing) }
                PHButton("Cancel", kind: .ghost) { dismissDialog($showConfirm) }
            }
        }
    }

    private func join(_ slot: ListingSlot, listing: Listing) {
        isJoining = true
        Task {
            defer { isJoining = false }
            do {
                let position = try await store.join(slot: slot, listing: listing, people: people)
                dismissDialog($showConfirm)
                store.toast = "You're on the waitlist — #\(position) in line. We'll notify you if a spot opens."
                showWaitlist = true
            } catch {
                dismissDialog($showConfirm)
                errorMessage = "Couldn't join the waitlist. Check your connection and try again."
            }
        }
    }

    private func loadSlots() async {
        do {
            slots = try await store.slots(activityId: listingId)
            errorMessage = nil
        } catch {
            errorMessage = "Couldn't load the time slots. Pull back and try again."
        }
        isLoading = false
    }
}
