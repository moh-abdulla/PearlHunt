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
        paymentMethod == .cardSimulated ?
