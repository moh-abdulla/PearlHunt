import Foundation
import Observation
 
@MainActor
@Observable
final class BookingFlowViewModel {
    let activityId: String
 
    private(set) var activity: BookableActivity?
    private(set) var slots: [TimeSlot] = []
    var selectedDay: Date?
    var selectedSlot: TimeSlot?
    var people = 1
    var paymentMethod: PaymentMethod = .payAtVenue
 
    // demo card details. only the last 4 digits are saved
    var cardName = ""
    var cardNumber = ""
    var cardExpiry = ""
    var cardCVV = ""
    var cardNameError: String?
    var cardNumberError: String?
    var cardExpiryError: String?
    var cardCVVError: String?
 
    private(set) var isLoading = false
    private(set) var isBooking = false
    var errorMessage: String?
    private(set) var confirmedBooking: Booking?
    private(set) var waitlistedBooking: Booking?
    private(set) var waitlistPosition = 1
 
    private let service = BookingService()
 
    // set by the first booking screen, so the last screen can close the whole flow
    @ObservationIgnored var onFinish: () -> Void = {}
 
    init(activityId: String) {
        self.activityId = activityId
    }
 
    func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            activity = try await service.fetchActivity(id: activityId)
            slots = try await service.fetchUpcomingSlots(activityId: activityId)
            if selectedDay == nil { selectedDay = days.first }
            // the picked slot may have changed (as an example, maybe it filled up), so refresh it
            if let current = selectedSlot {
                selectedSlot = slots.first { $0.id == current.id }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
 
    // days that have at least one slot
    var days: [Date] {
        let calendar = Calendar.current
        return Set(slots.map { calendar.startOfDay(for: $0.startDate) }).sorted()
    }
 
    var slotsForSelectedDay: [TimeSlot] {
        guard let selectedDay else { return [] }
        return slots.filter { Calendar.current.isDate($0.startDate, inSameDayAs: selectedDay) }
    }
 
    // a full time can't be booked, but you can join its waitlist
    var isWaitlist: Bool {
        selectedSlot?.isFull == true
    }
 
    var maxPeople: Int {
        if isWaitlist { return 8 }
        return max(1, min(selectedSlot?.spotsLeft ?? 1, 8))
    }
 
    var totalPrice: Double {
        (activity?.pricePerPerson ?? 0) * Double(people)
    }
 
    var totalText: String {
        totalPrice.bhdText
    }
 
    func selectDay(_ day: Date) {
        selectedDay = day
        if let slot = selectedSlot, !Calendar.current.isDate(slot.startDate, inSameDayAs: day) {
            selectedSlot = nil
        }
    }
 
    func select(_ slot: TimeSlot) {
        selectedSlot = slot
        if !slot.isFull {
            people = min(people, max(1, slot.spotsLeft))
        }
    }
 
    //before confirming
    // warns before booking if the activity is too close to cancel later
    var cancellationNotice: String? {
        guard let start = selectedSlot?.startDate else { return nil }
        let timeLeft = start.timeIntervalSinceNow
        if timeLeft < CancellationPolicy.graceMinimumNotice {
            return "This activity starts in less than 24 hours, so it can't be cancelled once booked."
        }
        if timeLeft < CancellationPolicy.cutoff {
            return "This activity starts in less than 48 hours. You can cancel for free for 1 hour after booking, then not at all."
        }
        return nil
    }
 
    var confirmTitle: String {
        paymentMethod == .cardSimulated ? "Pay \(totalText)?" : "Confirm booking?"
    }
 
    var confirmMessage: String {
        guard let activity, let slot = selectedSlot else { return "" }
        let what = summaryLine(activity: activity, slot: slot)
        if paymentMethod == .cardSimulated {
            return "\(what)\n\nYour card ending \(cardNumber.filter(\.isNumber).suffix(4)) will be charged \(totalText). This is a demo, so no real money is taken."
        }
        return "\(what)\n\nYou'll pay \(totalText) at the venue."
    }
 
    // where you'll be in line if you join now
    var nextWaitlistPosition: Int {
        (selectedSlot?.waitlistCount ?? 0) + 1
    }
 
    var waitlistMessage: String {
        guard let activity, let slot = selectedSlot else { return "" }
        return "\(summaryLine(activity: activity, slot: slot))\n\nYou'll be #\(nextWaitlistPosition) in line. Nothing is charged now."
    }
 
    private func summaryLine(activity: BookableActivity, slot: TimeSlot) -> String {
        let day = slot.startDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        let time = slot.startDate.formatted(date: .omitted, time: .shortened)
        let who = people == 1 ? "1 person" : "\(people) people"
        return "\(activity.title) on \(day) at \(time), \(who)."
    }
 
    //card form
    // keeps only digits and adds a space every 4, e.g. 4242 4242 4242 4242
    func formatCardNumber() {
        let digits = Array(cardNumber.filter(\.isNumber).prefix(16))
        let grouped = stride(from: 0, to: digits.count, by: 4)
            .map { String(digits[$0..<min($0 + 4, digits.count)]) }
            .joined(separator: " ")
        if grouped != cardNumber { cardNumber = grouped }
    }
 
    // turns 1228 into 12/28
    func formatExpiry() {
        let digits = String(cardExpiry.filter(\.isNumber).prefix(4))
        let formatted = digits.count > 2 ? "\(digits.prefix(2))/\(digits.dropFirst(2))" : digits
        if formatted != cardExpiry { cardExpiry = formatted }
    }
 
    func formatCVV() {
        let digits = String(cardCVV.filter(\.isNumber).prefix(3))
        if digits != cardCVV { cardCVV = digits }
    }
 
    func validateCard() -> Bool {
        cardNameError = cardName.trimmingCharacters(in: .whitespaces).isEmpty ? "Enter the name on the card." : nil
        cardNumberError = cardNumber.filter(\.isNumber).count == 16 ? nil : "Card number must be 16 digits."
        cardExpiryError = isValidExpiry(cardExpiry) ? nil : "Enter a valid expiry date (MM/YY)."
        cardCVVError = cardCVV.count == 3 ? nil : "CVV must be 3 digits."
        return cardNameError == nil && cardNumberError == nil && cardExpiryError == nil && cardCVVError == nil
    }
 
    // a card works until the end of its expiry month
    private func isValidExpiry(_ text: String) -> Bool {
        let parts = text.split(separator: "/")
        guard parts.count == 2, parts[1].count == 2,
              let month = Int(parts[0]), let year = Int(parts[1]),
              (1...12).contains(month) else { return false }
        let calendar = Calendar.current
        guard let firstOfMonth = calendar.date(from: DateComponents(year: 2000 + year, month: month, day: 1)),
              let endOfMonth = calendar.date(byAdding: .month, value: 1, to: firstOfMonth) else { return false }
        return endOfMonth > .now
    }
 
    //confirm
 
    func confirm(user: AppUser?) async {
        errorMessage = nil
        guard let user, let userId = user.id else {
            errorMessage = BookingError.notSignedIn.errorDescription
            return
        }
        guard let activity, let slot = selectedSlot, let slotId = slot.id else { return }
 
        let isCard = paymentMethod == .cardSimulated
        if isCard && !validateCard() { return }
 
        isBooking = true
        defer { isBooking = false }
 
        if let problem = await problem(with: slot, userId: userId) {
            errorMessage = problem.errorDescription
            return
        }
 
        // pretend to process the card payment
        if isCard {
            try? await Task.sleep(for: .seconds(1.5))
        }
 
        var booking = makeBooking(user: user, userId: userId, activity: activity,
                                  slot: slot, slotId: slotId, status: .confirmed)
        booking.paymentMethod = paymentMethod
        booking.paymentStatus = isCard ? .paid : .dueAtVenue
        booking.cardLast4 = isCard ? String(cardNumber.filter(\.isNumber).suffix(4)) : nil
        booking.paidAt = isCard ? .now : nil
        booking.confirmedAt = .now
 
        do {
            confirmedBooking = try await service.createBooking(booking)
        } catch {
            errorMessage = error.localizedDescription
            await load()
        }
    }
 
    func joinWaitlist(user: AppUser?) async {
        errorMessage = nil
        guard let user, let userId = user.id else {
            errorMessage = BookingError.notSignedIn.errorDescription
            return
        }
        guard let activity, let slot = selectedSlot, let slotId = slot.id else { return }
 
        isBooking = true
        defer { isBooking = false }
 
        if let problem = await problem(with: slot, userId: userId) {
            errorMessage = problem.errorDescription
            return
        }
 
        var entry = makeBooking(user: user, userId: userId, activity: activity,
                                slot: slot, slotId: slotId, status: .waitlisted)
        entry.paymentStatus = .notCharged
 
        do {
            let saved = try await service.joinWaitlist(entry)
            waitlistPosition = (try? await service.waitlistPosition(of: saved)) ?? nextWaitlistPosition
            waitlistedBooking = saved
        } catch {
            errorMessage = error.localizedDescription
            await load()
        }
    }
 
    // you can't book or wait for the same time twice, or book two things at the same time
    private func problem(with slot: TimeSlot, userId: String) async -> BookingError? {
        let mine = (try? await service.fetchBookings(userId: userId)) ?? []
        if mine.contains(where: { $0.slotId == slot.id && ($0.status == .confirmed || $0.status == .waitlisted) }) {
            return .alreadyOnThisTime
        }
        if let clash = mine.first(where: { $0.status == .confirmed && $0.overlaps(start: slot.startDate, end: slot.endDate) }) {
            return .clash(clash.activityTitle)
        }
        return nil
    }
 
    private func makeBooking(user: AppUser, userId: String, activity: BookableActivity,
                             slot: TimeSlot, slotId: String, status: BookingStatus) -> Booking {
        Booking(
            id: nil,
            reference: Booking.makeReference(),
            activityId: activityId,
            activityTitle: activity.title,
            activityCategory: activity.category,
            providerName: activity.providerName,
            location: activity.locationName,
            userId: userId,
            userName: user.fullName,
            slotId: slotId,
            startDate: slot.startDate,
            endDate: slot.endDate,
            people: people,
            totalPrice: totalPrice,
            status: status,
            paymentMethod: .payAtVenue,
            waitlistPosition: nil,
            createdAt: .now
        )
    }
}
 
