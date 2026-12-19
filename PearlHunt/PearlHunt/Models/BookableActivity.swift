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

    var priceText: String {
        "BHD " + pricePerPerson.formatted(.number.precision(.fractionLength(0...3)))
    }
}
