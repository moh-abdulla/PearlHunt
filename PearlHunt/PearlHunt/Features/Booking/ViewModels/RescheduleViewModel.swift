import Foundation
import Observation

@MainActor
@Observable
final class RescheduleViewModel {
    let booking: Booking

    private(set) var slots: [TimeSlot] = []
    var selectedSlot: TimeSlot?
    private(set) var isLoading = false
    private(set) var isSaving = false
    var errorMessage: String?
    private(set) var rescheduled: Booking?

    private let service = BookingService()

    init(booking: Booking) {
        self.booking = booking
    }

    // the other upcoming times of the same activity
    func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            slots = try await service.fetchUpcomingSlots(activityId: booking.activityId)
                .filter { $0.id != booking.slotId }
            if let current = selectedSlot {
                selectedSlot = slots.first { $0.id == current.id }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    var days: [(day: Date, slots: [TimeSlot])] {
        let grouped = Dictionary(grouping: slots) { Calendar.current.startOfDay(for: $0.startDate) }
        return grouped.keys.sorted().map { ($0, grouped[$0] ?? []) }
    }

    // a time only works if the whole group fits
    func fits(_ slot: TimeSlot) -> Bool {
        slot.spotsLeft >= booking.people
    }

    var confirmMessage: String {
        guard let slot = selectedSlot else { return "" }
        let newDay = slot.startDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        return "From \(booking.dateText), \(booking.timeText)\nto \(newDay), \(slot.timeText)"
    }

    func reschedule(userId: String?) async {
        guard let slot = selectedSlot, let userId else { return }
        errorMessage = nil
        isSaving = true
        defer { isSaving = false }

        // the new time cannot overlap another of your bookings
        let mine = (try? await service.fetchBookings(userId: userId)) ?? []
        if let clash = mine.first(where: {
            $0.id != booking.id && $0.status == .confirmed && $0.overlaps(start: slot.startDate, end: slot.endDate)
        }) {
            errorMessage = BookingError.clash(clash.activityTitle).errorDescription
            return
        }

        do {
            rescheduled = try await service.reschedule(booking, to: slot)
        } catch {
            errorMessage = error.localizedDescription
            await load()
        }
    }
}
