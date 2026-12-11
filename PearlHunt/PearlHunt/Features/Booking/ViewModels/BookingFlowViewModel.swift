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

    private(set) var isLoading = false
    private(set) var isBooking = false
    var errorMessage: String?
    private(set) var confirmedBooking: Booking?

    private let service = BookingService()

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

    var maxPeople: Int {
        max(1, min(selectedSlot?.spotsLeft ?? 1, 8))
    }

    var totalPrice: Double {
        (activity?.pricePerPerson ?? 0) * Double(people)
    }

    var totalText: String {
        "BHD " + totalPrice.formatted(.number.precision(.fractionLength(0...3)))
    }

    func selectDay(_ day: Date) {
        selectedDay = day
        if let slot = selectedSlot, !Calendar.current.isDate(slot.startDate, inSameDayAs: day) {
            selectedSlot = nil
        }
    }

    func select(_ slot: TimeSlot) {
        selectedSlot = slot
        people = min(people, max(1, slot.spotsLeft))
    }

    func confirm(user: AppUser?) async {
        errorMessage = nil
        guard let user, let userId = user.id else {
            errorMessage = BookingError.notSignedIn.errorDescription
            return
        }
        guard let activity, let slot = selectedSlot, let slotId = slot.id else { return }

        isBooking = true
        defer { isBooking = false }

        let booking = Booking(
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
            status: .confirmed,
            paymentMethod: paymentMethod,
            waitlistPosition: nil,
            createdAt: .now
        )

        do {
            confirmedBooking = try await service.createBooking(booking)
        } catch {
            errorMessage = error.localizedDescription
            await load()
        }
    }
}
