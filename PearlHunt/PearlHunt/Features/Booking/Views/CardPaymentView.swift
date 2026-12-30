import SwiftUI

// this is a demo card payment. Nothing is actually being charged, the details are only going to  be checked and the last 4 digits are saved
struct CardPaymentView: View {
    @Bindable var viewModel: BookingFlowViewModel
    @Environment(SessionStore.self) private var session
    @State private var askToConfirm = false
    @State private var showReceipt = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.l) {
                HStack {
                    Text("Amount to pay").font(.phHeadline).foregroundStyle(Color.phInk)
                    Spacer()
                    Text(viewModel.totalText).font(.phTitle2).foregroundStyle(Color.phBrand)
                }
                .phCard()

                MessageBanner(text: "Demo payment, no real card is charged. You can use 4242 4242 4242 4242.", style: .info)

                PHTextField("Name on card", text: $viewModel.cardName, systemImage: "person",
                            prompt: "Mohamed Abdulla", contentType: .name, error: viewModel.cardNameError)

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
        .navigationTitle("Card payment")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: viewModel.cardNumber) { viewModel.formatCardNumber() }
        .onChange(of: viewModel.cardExpiry) { viewModel.formatExpiry() }
        .onChange(of: viewModel.cardCVV) { viewModel.formatCVV() }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: PHSpacing.s) {
                BookingPolicyBar(viewModel: viewModel)
                PHButton("Pay \(viewModel.totalText)", isLoading: viewModel.isBooking) {
                    if viewModel.validateCard() { askToConfirm = true }
                }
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
        .navigationDestination(isPresented: $showReceipt) {
            if let booking = viewModel.confirmedBooking {
                BookingReceiptView(booking: booking, justBooked: true, onDone: viewModel.onFinish)
            }
        }
    }
}

extension View {
    // "are you sure?" popup before booking or paying
    func confirmBookingAlert(isPresented: Binding<Bool>, viewModel: BookingFlowViewModel,
                             onConfirm: @escaping () -> Void) -> some View {
        alert(viewModel.confirmTitle, isPresented: isPresented) {
            Button("Go back", role: .cancel) {}
            Button(viewModel.paymentMethod == .cardSimulated ? "Pay now" : "Confirm", action: onConfirm)
        } message: {
            Text(viewModel.confirmMessage)
        }
    }
}
