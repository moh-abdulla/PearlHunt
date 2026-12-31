import SwiftUI

// this is to move an upcoming booking to another time of the same activity
struct RescheduleView: View {
    var onRescheduled: (Booking) -> Void

    @State private var viewModel: RescheduleViewModel
    @State private var askToConfirm = false
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    init(booking: Booking, onRescheduled: @escaping (Booking) -> Void) {
        _viewModel = State(initialValue: RescheduleViewModel(booking: booking))
        self.onRescheduled = onRescheduled
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.l) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Current time").phOverline()
                    Text(viewModel.booking.activityTitle)
                        .font(.phHeadline)
                        .foregroundStyle(Color.phInk)
                    Text("\(viewModel.booking.dateText) · \(viewModel.booking.timeText)")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk2)
                    Text(viewModel.booking.peopleText)
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .phCard()

                MessageBanner(text: infoText, style: .info)

                if let error = viewModel.errorMessage {
                    MessageBanner(text: error)
                }

                if viewModel.isLoading && viewModel.slots.isEmpty {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, PHSpacing.xl)
                } else if viewModel.slots.isEmpty {
                    // if loading failed the error above says so
                    if viewModel.errorMessage == nil {
                        EmptyStateView(systemImage: "calendar.badge.exclamationmark",
                                       title: "No other times",
                                       message: "The provider hasn't added any other upcoming times for this activity.")
                    }
                } else {
                    ForEach(viewModel.days, id: \.day) { day in
                        VStack(alignment: .leading, spacing: PHSpacing.s) {
                            Text(day.day.formatted(.dateTime.weekday(.wide).day().month(.wide))).phOverline()
                            ForEach(day.slots) { slot in
                                RescheduleSlotRow(slot: slot,
                                                  fits: viewModel.fits(slot),
                                                  people: viewModel.booking.people,
                                                  isSelected: viewModel.selectedSlot?.id == slot.id) {
                                    viewModel.selectedSlot = slot
                                }
                            }
                        }
                    }
                }
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .navigationTitle("Reschedule")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            PHButton("Move my booking", isLoading: viewModel.isSaving) { askToConfirm = true }
                .disabled(viewModel.selectedSlot == nil)
                .padding(.horizontal, PHSpacing.l)
                .padding(.top, PHSpacing.s)
                .background(Color.phBackground)
        }
        .alert("Move your booking?", isPresented: $askToConfirm) {
            Button("Go back", role: .cancel) {}
            Button("Move booking") {
                Task {
                    await viewModel.reschedule(userId: session.currentUser?.id)
                    if let moved = viewModel.rescheduled {
                        onRescheduled(moved)
                        dismiss()
                    }
                }
            }
        } message: {
            Text(viewModel.confirmMessage)
        }
        .task { await viewModel.load() }
        .refreshable {
            viewModel.errorMessage = nil
            await viewModel.load()
        }
    }

    private var infoText: String {
        if viewModel.booking.needsMoveAnswer {
            return "The provider moved your session, so you can pick another time. The price stays the same."
        }
        return "You can reschedule until 2 days before the start. The price stays the same, and your old spots are offered to that time's waitlist."
    }
}

private struct RescheduleSlotRow: View {
    let slot: TimeSlot
    let fits: Bool
    let people: Int
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(slot.timeText)
                    .font(.phHeadline)
                    .foregroundStyle(fits ? Color.phInk : Color.phInk3)
                Spacer()
                Text(fits ? slot.availabilityText : "Not enough spots for \(people)")
                    .font(.phFootnote)
                    .foregroundStyle(fits ? Color.phSuccess : Color.phInk3)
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
        .disabled(!fits)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
