import SwiftUI
 
// first step of the booking process: pick a day and a time. opened from Book now on the activity page (F1).
// full times can be picked too, to join their waitlist
struct BookingFlowView: View {
    @State private var viewModel: BookingFlowViewModel
    @State private var showSummary = false
    @Environment(\.dismiss) private var dismiss
 
    init(listingId: String, finishTitle: String = "Back to activity") {
        _viewModel = State(initialValue: BookingFlowViewModel(activityId: listingId, finishTitle: finishTitle))
    }
 
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.l) {
                if let activity = viewModel.activity {
                    ActivitySummaryCard(activity: activity)
                }
 
                if let error = viewModel.errorMessage {
                    MessageBanner(text: error)
                }
 
                if viewModel.isLoading && viewModel.slots.isEmpty {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, PHSpacing.xxl)
                } else if viewModel.isUnavailable {
                    EmptyStateView(systemImage: "calendar.badge.exclamationmark",
                                   title: "Not taking bookings",
                                   message: "This activity isn't available to book right now.")
                } else if viewModel.slots.isEmpty {
                    // if loading failed the error above says so, and it isn't the provider's fault
                    if viewModel.errorMessage == nil {
                        EmptyStateView(systemImage: "calendar.badge.exclamationmark",
                                       title: "No upcoming times",
                                       message: "The provider hasn't added any dates yet. Check back soon.")
                    }
                } else {
                    Text("Choose a date").phOverline()
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: PHSpacing.xs) {
                            ForEach(viewModel.days, id: \.self) { day in
                                ChipView(day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)),
                                         isSelected: viewModel.selectedDay == day) {
                                    viewModel.selectDay(day)
                                }
                            }
                        }
                    }
                    .scrollClipDisabled()
 
                    Text("Pick a time").phOverline()
                    VStack(spacing: PHSpacing.s) {
                        ForEach(viewModel.slotsForSelectedDay) { slot in
                            SlotRow(slot: slot, isSelected: viewModel.selectedSlot?.id == slot.id) {
                                viewModel.select(slot)
                            }
                        }
                    }
                }
            }
            .padding(PHSpacing.l)
            .animation(.snappy, value: viewModel.selectedDay)
        }
        .phScreenBackground()
        .navigationTitle("Choose a time")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            PHButton(viewModel.isWaitlist ? "Continue to waitlist" : "Continue") { showSummary = true }
                .disabled(viewModel.selectedSlot == nil || viewModel.isUnavailable)
                .padding(.horizontal, PHSpacing.l)
                .padding(.top, PHSpacing.s)
                .background(Color.phBackground)
        }
        .navigationDestination(isPresented: $showSummary) {
            BookingSummaryView(viewModel: viewModel)
        }
        .task { await viewModel.load() }
        .onAppear {
            viewModel.onFinish = {
                // close the screens opened after this one first, then this one,
                // so the button on the last screen goes all the way back to where Book now was tapped
                showSummary = false
                Task {
                    try? await Task.sleep(for: .milliseconds(500))
                    dismiss()
                }
            }
        }
        .refreshable { await viewModel.refresh() }
    }
}
 
struct ActivitySummaryCard: View {
    let activity: BookableActivity
 
    var body: some View {
        HStack(spacing: PHSpacing.s) {
            CategoryThumbnail(category: activity.category)
            VStack(alignment: .leading, spacing: 3) {
                Text(activity.title)
                    .font(.phHeadline)
                    .foregroundStyle(Color.phInk)
                Text("Run by \(activity.providerName)")
                    .font(.phFootnote)
                    .foregroundStyle(Color.phInk2)
                Text("\(activity.priceText) per person")
                    .font(.phFootnote)
                    .foregroundStyle(Color.phBrand)
            }
            Spacer(minLength: 0)
        }
        .phCard()
    }
}
 
private struct SlotRow: View {
    let slot: TimeSlot
    let isSelected: Bool
    let action: () -> Void
 
    var body: some View {
        Button(action: action) {
            HStack {
                Text(slot.timeText)
                    .font(.phHeadline)
                    .foregroundStyle(Color.phInk)
                Spacer()
                Text(slot.isFull ? "Full · join the waitlist" : slot.availabilityText)
                    .font(.phFootnote)
                    .foregroundStyle(slot.isFull || slot.spotsLeft <= 2 ? Color.phWarning : Color.phSuccess)
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.phBrand)
                }
            }
            .padding(.horizontal, PHSpacing.m)
            .frame(minHeight: 56)
            .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous)
                    .strokeBorder(isSelected ? Color.phBrand : Color.phLine, lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
