import SwiftUI

struct BookingSummaryView: View {
    @Bindable var viewModel: BookingFlowViewModel
    @Environment(SessionStore.self) private var session
    @State private var showConfirmed = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.l) {
                if let activity = viewModel.activity {
                    ActivitySummaryCard(activity: activity)
                }

                if let slot = viewModel.selectedSlot {
                    VStack(spacing: 0) {
                        SummaryRow(label: "Date", value: slot.startDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                        Divider().overlay(Color.phLine)
                        SummaryRow(label: "Time", value: slot.timeText)
                        Divider().overlay(Color.phLine)
                        SummaryRow(label: "Location", value: viewModel.activity?.locationName ?? "")
                    }
                    .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous).strokeBorder(Color.phLine))
                }

                Stepper(value: $viewModel.people, in: 1...viewModel.maxPeople) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("People").font(.phHeadline).foregroundStyle(Color.phInk)
                        Text("\(viewModel.selectedSlot?.spotsLeft ?? 0) spots left in this time")
                            .font(.phFootnote)
                            .foregroundStyle(Color.phInk2)
                    }
                }
                .phCard()

                VStack(alignment: .leading, spacing: PHSpacing.s) {
                    Text("Payment").phOverline()
                    Picker("Payment", selection: $viewModel.paymentMethod) {
                        Text(PaymentMethod.payAtVenue.label).tag(PaymentMethod.payAtVenue)
                        Text(PaymentMethod.cardSimulated.label).tag(PaymentMethod.cardSimulated)
                    }
                    .pickerStyle(.segmented)
                    Text(viewModel.paymentMethod == .payAtVenue
                         ? "Pay with cash or BenefitPay on the day."
                         : "Demo only — no real payment is taken.")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk2)
                }

                HStack {
                    Text("Total").font(.phHeadline).foregroundStyle(Color.phInk)
                    Spacer()
                    Text(viewModel.totalText).font(.phTitle2).foregroundStyle(Color.phBrand)
                }

                MessageBanner(text: "Free cancellation up to 48 hours before the start time.", style: .info)

                if let error = viewModel.errorMessage {
                    MessageBanner(text: error)
                }
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .navigationTitle("Booking summary")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            PHButton("Confirm booking", isLoading: viewModel.isBooking) {
                Task {
                    await viewModel.confirm(user: session.currentUser)
                    if viewModel.confirmedBooking != nil { showConfirmed = true }
                }
            }
            .disabled(viewModel.selectedSlot == nil)
            .padding(.horizontal, PHSpacing.l)
            .padding(.top, PHSpacing.s)
            .background(.bar)
        }
        .navigationDestination(isPresented: $showConfirmed) {
            if let booking = viewModel.confirmedBooking {
                BookingConfirmedView(booking: booking)
            }
        }
    }
}

private struct SummaryRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label).font(.phSubhead).foregroundStyle(Color.phInk2)
            Spacer()
            Text(value).font(.phCallout).foregroundStyle(Color.phInk)
        }
        .padding(.horizontal, PHSpacing.m)
        .frame(minHeight: 48)
    }
}
