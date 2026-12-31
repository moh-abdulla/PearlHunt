import SwiftUI

// shown after joining the waitlist for a full time
struct WaitlistJoinedView: View {
    let booking: Booking
    let position: Int
    var finishTitle = "Back to activity"
    var onDone: () -> Void = {}

    var body: some View {
        ScrollView {
            VStack(spacing: PHSpacing.l) {
                VStack(spacing: PHSpacing.xs) {
                    Image(systemName: "hourglass.circle.fill")
                        .font(.system(size: 56))
                        .foregroundStyle(Color.phWarning)
                    Text("You're on the waitlist")
                        .font(.phTitle1)
                        .foregroundStyle(Color.phInk)
                    Text("#\(position) in line")
                        .font(.phTitle2)
                        .foregroundStyle(Color.phBrand)
                    Text("\(booking.activityTitle)\n\(booking.dateText) · \(booking.timeText) · \(booking.peopleText)")
                        .font(.phSubhead)
                        .foregroundStyle(Color.phInk2)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, PHSpacing.l)

                VStack(alignment: .leading, spacing: PHSpacing.s) {
                    Text("How it works").phOverline()
                    Label("If someone cancels, the first person in line whose group fits gets the spot.", systemImage: "person.2")
                    Label(confirmedText, systemImage: "checkmark.circle")
                    Label("Nothing is charged while you wait.", systemImage: "creditcard")
                    Label("You'll find your place in line in My bookings, and can leave the waitlist from there any time.", systemImage: "rectangle.portrait.and.arrow.right")
                }
                .font(.phFootnote)
                .foregroundStyle(Color.phInk2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .phCard()
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .navigationBarBackButtonHidden(true)
        // one clear way out: back to where Book now was tapped
        .safeAreaInset(edge: .bottom) {
            PHButton(finishTitle) { onDone() }
                .padding(.horizontal, PHSpacing.l)
                .padding(.top, PHSpacing.s)
                .background(Color.phBackground)
        }
    }

    // what happens when they get a spot, with the deposit if a card was added
    private var confirmedText: String {
        if let deposit = booking.depositAmount, deposit > 0, let last4 = booking.cardLast4 {
            return "You're then booked automatically. A \(deposit.bhdText) deposit is charged to card •••• \(last4), and you pay the rest at the venue."
        }
        return "You're then booked automatically, and you pay at the venue."
    }
}
