import SwiftUI

// this is a demo card payment. Nothing is actually being charged, the details are only going to be checked and the last 4 digits are saved.
// it's used three ways: paying in full by card, paying the 50% deposit for pay at venue,
// and saving a card on the waitlist so the deposit can be charged if a spot opens
struct CardPaymentView: View {
    @Bindable var viewModel: BookingFlowViewModel
    @Environment(SessionStore.self) private var session
    @State private var askToConfirm = false
    @State private var askToJoinWaitlist = false
    @State private var showReceipt = false
    @State private var showWaitlisted = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.l) {
                VStack(alignment: .leading, spacing: PHSpacing.xs) {
                    HStack {
                        Text(amountTitle).font(.phHeadline).foregroundStyle(Color.phInk)
                        Spacer()
                        Text(viewModel.isWaitlist ? viewModel.depositText : viewModel.amountToPayNowText)
                            .font(.phTitle2)
                            .foregroundStyle(Color.phBrand)
                    }
                    if isDeposit {
                        Text(viewModel.isWaitlist
                             ? "Nothing is charged now. If you get a spot, this deposit is charged and you pay the other \(viewModel.restAtVenueText) at the venue."
                             : "You pay the other \(viewModel.restAtVenueText) at the venue. If you don't show up, the deposit isn't refunded.")
                            .font(.phFootnote)
                            .foregroundStyle(Color.phInk2)
                    }
                }
                .phCard()

                MessageBanner(text: "Demo payment, no real card is charged. You can use 4242 4242 4242 4242.", style: .info)

                PHTextField("Name on card", text: $viewModel.cardName, systemImage: "person",
                            prompt: "Ali Ahmed", contentType: .name, error: viewModel.cardNameError)

                PHTextField("Card number", text: $viewModel.cardNumber, systemImage: "creditcard",
                            prompt: "1234 5678 9012 3456", keyboard: .numberPad, error: viewModel.cardNumberError)

                HStack(alignment: .top, spacing: PHSpacing.s) {
                    PHTextField("Expiry", text: $viewModel.cardExpiry, systemImage: "calendar",
                                prompt: "MM/YY", keyboard: .numberPad, error: viewModel.cardExpiryError)
                    PHTextField("CVV", text: $viewModel.cardCVV, systemImage: "lock",
                                prompt: "123", isSecure: true, keyboard: .numberPad, error: viewModel.cardCVVError)
                }

                if let error = viewModel.errorMessage {
                    MessageBanner(text: error)
                }
            }
            .padding(PHSpacing.l)
        }
        .scrollDismissesKeyboard(.interactively)
        .phScreenBackground()
        .navigationTitle(screenTitle)
        .navigationBarTitleDisplayMode(.inline)
        // tidy up while typing, and clear a field's error once it's being fixed
        .onChange(of: viewModel.cardName) { viewModel.cardNameError = nil }
        .onChange(of: viewModel.cardNumber) {
            viewModel.formatCardNumber()
            viewModel.cardNumberError = nil
        }
        .onChange(of: viewModel.cardExpiry) {
            viewModel.formatExpiry()
            viewModel.cardExpiryError = nil
        }
        .onChange(of: viewModel.cardCVV) {
            viewModel.formatCVV()
            viewModel.cardCVVError = nil
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: PHSpacing.s) {
                BookingPolicyBar(viewModel: viewModel)
                PHButton(buttonTitle, isLoading: viewModel.isBooking) {
                    guard viewModel.validateCard() else { return }
                    if viewModel.isWaitlist {
                        askToJoinWaitlist = true
                    } else {
                        askToConfirm = true
                    }
                }
            }
            .padding(.horizontal, PHSpacing.l)
            .padding(.top, PHSpacing.s)
            .background(Color.phBackground)
        }
        .confirmBookingAlert(isPresented: $askToConfirm, viewModel: viewModel) {
            Task {
                await viewModel.confirm(user: session.currentUser)
                if viewModel.confirmedBooking != nil { showReceipt = true }
            }
        }
        .joinWaitlistAlert(isPresented: $askToJoinWaitlist, viewModel: viewModel) {
            Task {
                await viewModel.joinWaitlist(user: session.currentUser)
                if viewModel.waitlistedBooking != nil { showWaitlisted = true }
            }
        }
        .navigationDestination(isPresented: $showReceipt) {
            if let booking = viewModel.confirmedBooking {
                BookingReceiptView(booking: booking, justBooked: true,
                                   finishTitle: viewModel.finishTitle, onDone: viewModel.onFinish)
            }
        }
        .navigationDestination(isPresented: $showWaitlisted) {
            if let booking = viewModel.waitlistedBooking {
                WaitlistJoinedView(booking: booking, position: viewModel.waitlistPosition,
                                   finishTitle: viewModel.finishTitle, onDone: viewModel.onFinish)
            }
        }
    }

    private var isDeposit: Bool {
        viewModel.isWaitlist || viewModel.paymentMethod == .payAtVenue
    }

    private var screenTitle: String {
        if viewModel.isWaitlist { return "Card for your deposit" }
        return isDeposit ? "Pay deposit" : "Card payment"
    }

    private var amountTitle: String {
        if viewModel.isWaitlist { return "Deposit if you get a spot" }
        return isDeposit ? "Deposit to pay now" : "Amount to pay"
    }

    private var buttonTitle: String {
        if viewModel.isWaitlist { return "Join waitlist" }
        return isDeposit ? "Pay \(viewModel.depositText) deposit" : "Pay \(viewModel.totalText)"
    }
}

extension View {
    // "are you sure?" popup before booking or paying
    func confirmBookingAlert(isPresented: Binding<Bool>, viewModel: BookingFlowViewModel,
                             onConfirm: @escaping () -> Void) -> some View {
        alert(viewModel.confirmTitle, isPresented: isPresented) {
            Button("Go back", role: .cancel) {}
            Button(viewModel.needsCard ? "Pay now" : "Confirm", action: onConfirm)
        } message: {
            Text(viewModel.confirmMessage)
        }
    }

    // "are you sure?" popup before joining a waitlist
    func joinWaitlistAlert(isPresented: Binding<Bool>, viewModel: BookingFlowViewModel,
                           onJoin: @escaping () -> Void) -> some View {
        alert("Join the waitlist?", isPresented: isPresented) {
            Button("Go back", role: .cancel) {}
            Button("Join waitlist", action: onJoin)
        } message: {
            Text(viewModel.waitlistMessage)
        }
    }
}
