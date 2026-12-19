

import Foundation
import FirebaseFirestore

struct TimeSlot: Identifiable, Codable, Hashable {
    @DocumentID var id: String?
    var activityId: String
    var startDate: Date
    var endDate: Date
    var capacity: Int
    var bookedCount: Int
    var waitlistCount: Int

    var spotsLeft: Int {
        max(0, capacity - bookedCount)
    }

    var isFull: Bool {
        spotsLeft == 0
    }

    var timeText: String {
        let start = startDate.formatted(date: .omitted, time: .shortened)
        let end = endDate.formatted(date: .omitted, time: .shortened)
        return "\(start) – \(end)"
    }

    var availabilityText: String {
        switch spotsLeft {
        case 0: "Full"
        case 1: "1 spot left"
        default: "\(spotsLeft) spots left"
        }
    }
}
