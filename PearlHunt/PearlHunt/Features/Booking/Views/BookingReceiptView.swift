import SwiftUI

// this is the receipt for a booking. itll be shown right after booking, and from View on My Bookings
struct BookingReceiptView: View {
    let booking: Booking
    var justBooked = false
    var onDone: () -> Void = {}

    var body: some View {
        ScrollView {
            VStack(spacing: PHSpacing.l) {
                if justBooked {
                    header
                }
                receipt
                if booking.status != .cancelled {
                    policy
                }
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .navigationTitle(justBooked ? "" : "Receipt")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(justBooked)
        .toolbar {
            if justBooked {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { onDone() }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if justBooked {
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
            Text(isPaid ? "Your receipt is saved in My bookings." : "Pay at the venue on the day.")
                .font(.phSubhead)
                .foregroundStyle(Color.phInk2)
        }
        .frame(maxWidth: .infinity)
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
            Text("Booked \(booking.createdAt.formatted(date: .abbreviated, time: .shortened))")
                .font(.phFootnote)
                .foregroundStyle(Color.phInk2)

            Divider().overlay(Color.phLine)
            ReceiptRow(label: "Activity", value: booking.activityTitle)
            ReceiptRow(label: "Provider", value: booking.providerName)
            ReceiptRow(label: "Location", value: booking.location)
            ReceiptRow(label: "Date", value: booking.dateText)
            ReceiptRow(label: "Time", value: booking.timeText)

            Divider().overlay(Color.phLine)
            ReceiptRow(label: "\(booking.pricePerPerson.bhdText) × \(booking.peopleText)", value: booking.priceText)
            ReceiptRow(label: "Total", value: booking.priceText, isBold: true)

            Divider().overlay(Color.phLine)
            ReceiptRow(label: "Payment", value: paymentText)
            if let paidAt = booking.paidAt {
                ReceiptRow(label: "Paid", value: paidAt.formatted(date: .abbreviated, time: .shortened))
            }
            if booking.status == .cancelled {
                if let cancelledAt = booking.cancelledAt {
                    ReceiptRow(label: "Cancelled", value: cancelledAt.formatted(date: .abbreviated, time: .shortened))
                }
                ReceiptRow(label: "Refund", value: (booking.refundAmount ?? 0).bhdText, isBold: true)
            }
        }
        .phCard()
    }

    private var policy: some View {
        VStack(alignment: .leading, spacing: PHSpacing.xs) {
            Text("Cancellation policy").phOverline()
            ForEach(CancellationPolicy.lines(for: booking), id: \.self) { line in
                Label(line, systemImage: "clock")
                    .font(.phFootnote)
                    .foregroundStyle(Color.phInk2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .phCard()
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
        case .paid: .success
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
