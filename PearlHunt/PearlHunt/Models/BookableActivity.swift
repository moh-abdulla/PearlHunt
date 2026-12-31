import Foundation
import FirebaseFirestore

// these here are the parts of a provider's listing (listings collection, F2) that booking needs
struct BookableActivity: Identifiable, Decodable, Hashable {
    @DocumentID var id: String?
    var title: String
    var category: String
    var providerName: String
    var locationName: String
    var pricePerPerson: Double
    var status: String?

    // archived, rejected or waiting for approval = it can't be booked, for example from Book again on an old booking
    var isBookable: Bool {
        status == nil || status == ListingStatus.approved.rawValue
    }

    var priceText: String {
        "BHD " + pricePerPerson.formatted(.number.precision(.fractionLength(0...3)))
    }
}
