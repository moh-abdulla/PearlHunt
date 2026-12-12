import SwiftUI

struct BookingConfirmedView: View {
    let booking: Booking

    var body: some View {
        VStack(spacing: PHSpacing.m) {
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 64))
                .foregroundStyle(Color.phSuccess)
            Text("Booking confirmed!")
                .font(.phTitle1)
                .foregroundStyle(Color.phInk)
            Text("\(booking.activityTitle) · \(booking.dateText), \(booking.timeText)")
                .font(.phBody)
                .foregroundStyle(Color.phInk2)
                .multilineTextAlignment(.center)

            VStack(spacing: 4) {
                Text("Booking reference").phOverline()
                Text(booking.reference)
                    .font(.phTitle2)
                    .foregroundStyle(Color.phInk)
                Text("\(booking.peopleText) · \(booking.priceText) · \(booking.paymentMethod.label)")
                    .font(.phFootnote)
                    .foregroundStyle(Color.phInk2)
            }
            .frame(maxWidth: .infinity)
            .phCard()
            Spacer()
        }
        .padding(PHSpacing.l)
        .phScreenBackground()
        .navigationBarBackButtonHidden(true)
        .safeAreaInset(edge: .bottom) {
            NavigationLink {
                MyBookingsView()
            } label: {
                Text("View my bookings")
                    .font(.phButton)
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(PHButtonStyle(kind: .primary))
            .padding(.horizontal, PHSpacing.l)
            .padding(.top, PHSpacing.s)
        }
    }
}
