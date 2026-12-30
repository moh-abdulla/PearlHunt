import SwiftUI

struct BookingSummaryView: View {
    @Bindable var viewModel: BookingFlowViewModel
    @Environment(SessionStore.self) private var session
    @State private var askToConfirm = false
    @State private var askToJoinWaitlist = false
    @State private var showCardPayment = false
    @State private var showReceipt = false
    @State private var showWaitlisted = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.l) {
                if let activity = viewModel.activity {
                    ActivitySummaryCard(activity: activity)
                }

                if viewModel.isWaitlist {
                    MessageBanner(text: "This time is full. Join the waitlist, and if a spot opens your booking is confirmed automatically and you pay at the venue. Nothing is charged now.", style: .info)
                }

                if let slot = viewModel.selectedSlot {
                    VStack(spacing: 0) {
                        BookingSummaryRow(label: "Date", value: slot.startDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                        Divider().overlay(Color.phLine)
                        BookingSummaryRow(label: "Time", value: slot.timeText)
                        Divider().overlay(Color.phLine)
                        BookingSummaryRow(label: "Location", value: viewModel.activity?.locationName ?? "")
                    }
                    .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous).strokeBorder(Color.phLine))
                }

                Stepper(value: $viewModel.people, in: 1...viewModel.maxPeople) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("People").font(.phHeadline).foregroundStyle(Color.phInk)
                        Text(viewModel.isWaitlist
                             ? "\(viewModel.selectedSlot?.waitlistCount ?? 0) already waiting"
                             : "\(viewModel.selectedSlot?.spotsLeft ?? 0) spots left in this time")
                            .font(.phFootnote)
                            .foregroundStyle(Color.phInk2)
                    }
                }
                .phCard()

                if !viewModel.isWaitlist {
                    VStack(alignment: .leading, spacing: PHSpacing.s) {
                        Text("Payment").phOverline()
                        Picker("Payment", selection: $viewModel.paymentMethod) {
                            Text(PaymentMethod.payAtVenue.label).tag(PaymentMethod.payAtVenue)
                            Text(PaymentMethod.cardSimulated.label).tag(PaymentMethod.cardSimulated)
                        }
                        .pickerStyle(.segmented)
                        Text(viewModel.paymentMethod == .payAtVenue
                             ? "Pay with cash or BenefitPay on the day."
                             : "Enter your card on the next screen. Demo only, no real payment is taken.")
                            .font(.phFootnote)
                            .foregroundStyle(Color.phInk2)
                    }
                }

                HStack {
                    Text(viewModel.isWaitlist ? "Total if confirmed" : "Total")
                        .font(.phHeadline)
                        .foregroundStyle(Color.phInk)
                    Spacer()
                    Text(viewModel.totalText).font(.phTitle2).foregroundStyle(Color.phBrand)
                }

                if let error = viewModel.errorMessage {
                    MessageBanner(text: error)
                }
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .navigationTitle(viewModel.isWaitlist ? "Join the waitlist" : "Booking summary")
        .navigationBarTitleDisplayMode(.inline)
        // the cancellation policy sits above the button, so it's always on screen before booking
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: PHSpacing.s) {
                BookingPolicyBar(viewModel: viewModel)
                PHButton(buttonTitle, isLoading: viewModel.isBooking) {
                    if viewModel.isWaitlist {
                        askToJoinWaitlist = true
                    } else if viewModel.paymentMethod == .cardSimulated {
                        showCardPayment = true
                    } else {
                        askToConfirm = true
                    }
                }
                .disabled(viewModel.selectedSlot == nil)
            }
            .padding(.horizontal, PHSpacing.l)
            .padding(.top, PHSpacing.s)
            .background(.bar)
        }
        .confirmBookingAlert(isPresented: $askToConfirm, viewModel: viewModel) {
            Task {
                await viewModel.confirm(user: session.currentUser)
                if viewModel.confirmedBooking != nil { showReceipt = true }
            }
        }
        .alert("Join the waitlist?", isPresented: $askToJoinWaitlist) {
            Button("Go back", role: .cancel) {}
            Button("Join waitlist") {
                Task {
                    await viewModel.joinWaitlist(user: session.currentUser)
                    if viewModel.waitlistedBooking != nil { showWaitlisted = true }
                }
            }
        } message: {
            Text(viewModel.waitlistMessage)
        }
        .navigationDestination(isPresented: $showCardPayment) {
            CardPaymentView(viewModel: viewModel)
        }
        .navigationDestination(isPresented: $showReceipt) {
            if let booking = viewModel.confirmedBooking {
                BookingReceiptView(booking: booking, justBooked: true, onDone: viewModel.onFinish)
            }
        }
        .navigationDestination(isPresented: $showWaitlisted) {
            if let booking = viewModel.waitlistedBooking {
                WaitlistJoinedView(booking: booking, position: viewModel.waitlistPosition, onDone: viewModel.onFinish)
            }
        }
    }

    private var buttonTitle: String {
        if viewModel.isWaitlist { return "Join waitlist" }
        return viewModel.paymentMethod == .cardSimulated ? "Continue to payment" : "Confirm booking"
    }
}

// the policy for the picked time, with the real dates if they book now.
// on the waitlist the free hour starts when they get a spot, so the general policy is shown
struct BookingPolicyBar: View {
    let viewModel: BookingFlowViewModel

    var body: some View {
        if viewModel.isWaitlist {
            CancellationPolicyView(steps: CancellationPolicy.generalSteps,
                                   title: "If you get a spot and cancel",
                                   note: CancellationPolicy.noShowNote)
        } else if let slot = viewModel.selectedSlot {
            CancellationPolicyView(steps: CancellationPolicy.steps(start: slot.startDate, confirmedAt: .now),
                                   note: CancellationPolicy.noShowNote)
        }
    }
}

private struct BookingSummaryRow: View {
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
