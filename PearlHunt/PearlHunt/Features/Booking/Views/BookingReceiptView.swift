import SwiftUI

// this is the receipt for a booking. itll be shown right after booking, and from View on My Bookings
struct BookingReceiptView: View {
    let booking: Booking
    var justBooked = false
    var finishTitle = "Back to activity"
    var onDone: () -> Void = {}

    var body: some View {
        ScrollView {
            VStack(spacing: PHSpacing.l) {
                if justBooked {
                    header
                }
                // the policy goes above the receipt details, so it's on screen without scrolling
                // it only matters while the booking can still happen
                if isActive {
                    policy
                }
                receipt
                if isActive {
                    checkInCode
                }
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .navigationTitle(justBooked ? "" : "Receipt")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(justBooked)
        // one clear way out after booking: back to where Book now was tapped.
        // the booking is already saved in My bookings
        .safeAreaInset(edge: .bottom) {
            if justBooked {
                PHButton(finishTitle) { onDone() }
                    .padding(.horizontal, PHSpacing.l)
                    .padding(.top, PHSpacing.s)
                    .background(.bar)
            }
        }
    }

    private var isActive: Bool {
        booking.status == .confirmed && !booking.hasEnded
    }

    // the provider scans this with Scan booking QR on the session's screen (F2)
    private var checkInCode: some View {
        VStack(spacing: PHSpacing.s) {
            Text("Check-in code").phOverline()
            BookingQRCode(reference: booking.reference)
            Text("Show this to the provider when you arrive.")
                .font(.phFootnote)
                .foregroundStyle(Color.phInk2)
        }
        .frame(maxWidth: .infinity)
        .phCard()
    }

    private var isPaid: Bool {
        booking.paymentStatus == .paid
    }

    private var header: some View {
        VStack(spacing: PHSpacing.xs) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 56))
                .foregroundStyle(Color.phSuccess)
            Text(isPaid ? "Payment successful" : "Booking confirmed")
                .font(.phTitle1)
                .foregroundStyle(Color.phInk)
            Text(headerSubtitle)
                .font(.phSubhead)
                .foregroundStyle(Color.phInk2)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private var headerSubtitle: String {
        if isPaid { return "Your receipt is saved in My bookings." }
        if booking.amountPaid > 0 { return "Deposit paid. Pay the other \(booking.amountDueAtVenue.bhdText) at the venue. Your receipt is saved in My bookings." }
        return "Pay at the venue on the day. Your booking is saved in My bookings."
    }

    // pay at venue with a deposit that was charged (also after cancelling, to show what was refunded)
    private var depositCharged: Double? {
        guard booking.paymentMethod == .payAtVenue, booking.paidAt != nil,
              let deposit = booking.depositAmount, deposit > 0 else { return nil }
        return deposit
    }

    private var receipt: some View {
        VStack(alignment: .leading, spacing: PHSpacing.s) {
            HStack {
                Text("Receipt").phOverline()
                Spacer()
                TagView(statusLabel, tone: statusTone)
            }
            Text(booking.reference)
                .font(.phTitle2)
                .foregroundStyle(Color.phInk)
            Text("Booked \(booking.createdAt.dayAndTime24Text)")
                .font(.phFootnote)
                .foregroundStyle(Color.phInk2)

            Divider().overlay(Color.phLine)
            ReceiptRow(label: "Activity", value: booking.activityTitle)
            ReceiptRow(label: "Provider", value: booking.providerName)
            ReceiptRow(label: "Location", value: booking.location)
            ReceiptRow(label: "Date", value: booking.dateText)
            ReceiptRow(label: "Time", value: booking.timeText)
            if let rescheduledAt = booking.rescheduledAt {
                ReceiptRow(label: "Rescheduled", value: rescheduledAt.dayAndTime24Text)
            }

            Divider().overlay(Color.phLine)
            ReceiptRow(label: "\(booking.pricePerPerson.bhdText) × \(booking.peopleText)", value: booking.priceText)
            ReceiptRow(label: "Total", value: booking.priceText, isBold: true)

            Divider().overlay(Color.phLine)
            ReceiptRow(label: "Payment", value: paymentText)
            if let deposit = depositCharged {
                ReceiptRow(label: depositLabel, value: deposit.bhdText)
            }
            if let paidAt = booking.paidAt {
                ReceiptRow(label: "Paid", value: paidAt.dayAndTime24Text)
            }
            if booking.status != .cancelled, booking.amountDueAtVenue > 0 {
                ReceiptRow(label: "Due at the venue", value: booking.amountDueAtVenue.bhdText, isBold: true)
            }
            if booking.status == .cancelled {
                if let cancelledAt = booking.cancelledAt {
                    ReceiptRow(label: "Cancelled", value: cancelledAt.dayAndTime24Text)
                }
                ReceiptRow(label: "Refund", value: (booking.refundAmount ?? 0).bhdText, isBold: true)
            }
        }
        .phCard()
    }

    private var policy: some View {
        CancellationPolicyView(steps: CancellationPolicy.steps(for: booking),
                               title: "Cancellation policy",
                               note: CancellationPolicy.note(for: booking))
            .phCard()
    }

    private var depositLabel: String {
        if let last4 = booking.cardLast4 { return "Deposit, card •••• \(last4)" }
        return "Deposit"
    }

    private var paymentText: String {
        if booking.paymentMethod == .cardSimulated, let last4 = booking.cardLast4 {
            return "Card •••• \(last4)"
        }
        return booking.paymentMethod.label
    }

    // bookings made before sprint 3 have no payment status, so fall back to the booking status
    private var statusLabel: String {
        booking.paymentStatus?.label ?? booking.status.label
    }

    private var statusTone: TagView.Tone {
        switch booking.paymentStatus {
        case .paid, .depositPaid: .success
        case .dueAtVenue: .pending
        case .refunded, .partlyRefunded: .info
        case .notCharged, .none: .neutral
        }
    }
}

private struct ReceiptRow: View {
    let label: String
    let value: String
    var isBold = false

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.phSubhead)
                .foregroundStyle(Color.phInk2)
            Spacer(minLength: PHSpacing.m)
            Text(value)
                .font(isBold ? .phHeadline : .phCallout)
                .foregroundStyle(Color.phInk)
                .multilineTextAlignment(.trailing)
        }
    }
}
