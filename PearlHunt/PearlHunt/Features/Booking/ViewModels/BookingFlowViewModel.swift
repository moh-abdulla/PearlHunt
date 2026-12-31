import Foundation
import Observation
 
@MainActor
@Observable
final class BookingFlowViewModel {
    let activityId: String
    // the button on the last screen, ex: "Back to activity", or "Back to my bookings" for Book again
    let finishTitle: String
 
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
 
    init(activityId: String, finishTitle: String = "Back to activity") {
        self.activityId = activityId
        self.finishTitle = finishTitle
    }
 
    func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            activity = try await service.fetchActivity(id: activityId)
            // the listing was deleted, for example from Book again on an old booking
            guard activity != nil else {
                slots = []
                errorMessage = BookingError.notAvailable.errorDescription
                return
            }
            slots = try await service.fetchUpcomingSlots(activityId: activityId)
            // start on the first day, also if the picked day has no times left
            let pickedDayIsGone = selectedDay.map { !days.contains($0) } ?? true
            if pickedDayIsGone { selectedDay = days.first }
            // the picked slot may have changed (as an example, maybe it filled up), so refresh it
            if let current = selectedSlot {
                selectedSlot = slots.first { $0.id == current.id }
                limitPeople()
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
 
    // the most people you can pick: every spot that's left, the same number the time shows.
    // on the waitlist it's the size of the session, because a bigger group could never get in
    var maxPeople: Int {
        guard let slot = selectedSlot else { return 1 }
        return max(1, slot.isFull ? slot.capacity : slot.spotsLeft)
    }

    // brings the number of people down if the picked time has less room
    private func limitPeople() {
        people = min(max(1, people), maxPeople)
    }

    // the activity was archived or is waiting for approval, so it can't be booked now
    var isUnavailable: Bool {
        activity?.isBookable == false
    }
 
    var totalPrice: Double {
        (activity?.pricePerPerson ?? 0) * Double(people)
    }
 
    var totalText: String {
        totalPrice.bhdText
    }

    // pay at venue is 50% by card now, the rest on the day. it follows the cancellation policy,
    // so if they don't show up the provider keeps it
    var depositAmount: Double {
        CancellationPolicy.deposit(for: totalPrice)
    }

    var depositText: String {
        depositAmount.bhdText
    }

    var restAtVenueText: String {
        (totalPrice - depositAmount).bhdText
    }

    // what's charged when they book: everything by card, or the deposit for pay at venue
    var amountToPayNow: Double {
        paymentMethod == .cardSimulated ? totalPrice : depositAmount
    }

    var amountToPayNowText: String {
        amountToPayNow.bhdText
    }

    // a card is needed to pay, or for the waitlist to charge the deposit if a spot opens.
    // free activities have nothing to charge
    var needsCard: Bool {
        isWaitlist ? depositAmount > 0 : amountToPayNow > 0
    }
 
    func selectDay(_ day: Date) {
        selectedDay = day
        if let slot = selectedSlot, !Calendar.current.isDate(slot.startDate, inSameDayAs: day) {
            selectedSlot = nil
        }
        errorMessage = nil
    }
 
    func select(_ slot: TimeSlot) {
        selectedSlot = slot
        limitPeople()
        errorMessage = nil
    }

    // pull to refresh
    func refresh() async {
        errorMessage = nil
        await load()
    }
 
    var confirmTitle: String {
        if paymentMethod == .cardSimulated { return "Pay \(totalText)?" }
        return depositAmount > 0 ? "Pay \(depositText) deposit?" : "Confirm booking?"
    }
 
    var confirmMessage: String {
        guard let activity, let slot = selectedSlot else { return "" }
        let what = summaryLine(activity: activity, slot: slot)
        if paymentMethod == .cardSimulated {
            return "\(what)\n\nYour card ending \(cardLast4) will be charged \(totalText). This is a demo, so no real money is taken."
        }
        if depositAmount > 0 {
            return "\(what)\n\nYour card ending \(cardLast4) will be charged a \(depositText) deposit now, and you pay the other \(restAtVenueText) at the venue. If you don't show up, the deposit isn't refunded. This is a demo, so no real money is taken."
        }
        return "\(what)\n\nThis activity is free, so there's nothing to pay."
    }

    private var cardLast4: String {
        String(cardNumber.filter(\.isNumber).suffix(4))
    }
 
    // where you'll be in line if you join now
    var nextWaitlistPosition: Int {
        (selectedSlot?.waitlistCount ?? 0) + 1
    }
 
    var waitlistMessage: String {
        guard let activity, let slot = selectedSlot else { return "" }
        let line = summaryLine(activity: activity, slot: slot)
        if depositAmount > 0 {
            return "\(line)\n\nYou'll be #\(nextWaitlistPosition) in line. Nothing is charged now. If you get a spot, a \(depositText) deposit is charged to your card ending \(cardLast4) and you pay the rest at the venue."
        }
        return "\(line)\n\nYou'll be #\(nextWaitlistPosition) in line. Nothing is charged now."
    }
 
    private func summaryLine(activity: BookableActivity, slot: TimeSlot) -> String {
        let day = slot.startDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        let time = slot.startDate.time24Text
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
        cardNameError = cardName.contains(where: \.isLetter) ? nil : "Enter the name on the card."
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
        // card dates are always gregorian, whatever calendar the phone uses
        let calendar = Calendar(identifier: .gregorian)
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
        guard let activity, let slot = selectedSlot, let slotId = slot.id else {
            errorMessage = BookingError.alreadyStarted.errorDescription
            return
        }
 
        let isCard = paymentMethod == .cardSimulated
        let usesCard = needsCard
        if usesCard && !validateCard() { return }
 
        isBooking = true
        defer { isBooking = false }
 
        if let problem = await problem(with: slot, userId: userId) {
            errorMessage = problem.errorDescription
            return
        }
 
        // pretend to process the card payment or the deposit
        if usesCard {
            try? await Task.sleep(for: .seconds(1.5))
        }
 
        var booking = makeBooking(user: user, userId: userId, activity: activity,
                                  slot: slot, slotId: slotId, status: .confirmed)
        booking.paymentMethod = paymentMethod
        if isCard {
            booking.paymentStatus = .paid
        } else {
            booking.paymentStatus = usesCard ? .depositPaid : .dueAtVenue
            booking.depositAmount = usesCard ? depositAmount : nil
        }
        booking.cardLast4 = usesCard ? cardLast4 : nil
        booking.paidAt = usesCard ? .now : nil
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
        guard let activity, let slot = selectedSlot, let slotId = slot.id else {
            errorMessage = BookingError.alreadyStarted.errorDescription
            return
        }
        if needsCard && !validateCard() { return }
 
        isBooking = true
        defer { isBooking = false }
 
        if let problem = await problem(with: slot, userId: userId) {
            errorMessage = problem.errorDescription
            return
        }
 
        // nothing is charged now. the card is saved so the deposit can be charged if a spot opens
        var entry = makeBooking(user: user, userId: userId, activity: activity,
                                slot: slot, slotId: slotId, status: .waitlisted)
        entry.paymentStatus = .notCharged
        entry.cardLast4 = needsCard ? cardLast4 : nil
        entry.depositAmount = needsCard ? depositAmount : nil
 
        do {
            let saved = try await service.joinWaitlist(entry)
            waitlistPosition = (try? await service.waitlistPosition(of: saved)) ?? nextWaitlistPosition
            waitlistedBooking = saved
        } catch {
            errorMessage = error.localizedDescription
            await load()
        }
    }
 
    // you can't book or wait for the same time twice, or have two things at the same time.
    // waitlist places count too, because they can turn into a booking at any moment
    private func problem(with slot: TimeSlot, userId: String) async -> BookingError? {
        guard !isUnavailable else { return .notAvailable }
        guard slot.startDate > .now else { return .alreadyStarted }
        let mine = (try? await service.fetchBookings(userId: userId)) ?? []
        if mine.contains(where: { $0.slotId == slot.id && ($0.status == .confirmed || $0.status == .waitlisted) }) {
            return .alreadyOnThisTime
        }
        if let clash = mine.first(where: { $0.status == .confirmed && $0.overlaps(start: slot.startDate, end: slot.endDate) }) {
            return .clash(clash.activityTitle)
        }
        if let waiting = mine.first(where: { $0.status == .waitlisted && $0.overlaps(start: slot.startDate, end: slot.endDate) }) {
            return .waitlistClash(waiting.activityTitle)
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
