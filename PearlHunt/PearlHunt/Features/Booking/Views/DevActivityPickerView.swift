#if DEBUG
import SwiftUI
import FirebaseFirestore

// this is a temporary test screen that lets me open the booking flow before Book now (Feature 1) is merged.
// this is only included in debug builds
struct DevActivityPickerView: View {
    @State private var activities: [BookableActivity] = []
    @State private var isWorking = false
    @State private var errorMessage: String?

    var body: some View {
        List {
            if let errorMessage {
                Text(errorMessage).foregroundStyle(Color.phBrand)
            }
            Section("Approved activities") {
                if activities.isEmpty {
                    Text("None yet").foregroundStyle(Color.phInk2)
                }
                ForEach(activities) { activity in
                    NavigationLink(activity.title) {
                        BookingFlowView(listingId: activity.id ?? "")
                    }
                }
            }
            Section {
                Button("Add a test activity with time slots") {
                    Task { await addTestActivity() }
                }
                .disabled(isWorking)
            }
        }
        .navigationTitle("Test booking")
        .task { await load() }
    }

    private func load() async {
        do {
            let snapshot = try await Firestore.firestore()
                .collection(FirestoreCollections.listings)
                .whereField("status", isEqualTo: "approved")
                .getDocuments()
            activities = snapshot.documents.compactMap { try? $0.data(as: BookableActivity.self) }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // this writes a listing in the same shape as Feature 2's Listing, plus 4 slots (one full)
    private func addTestActivity() async {
        isWorking = true
        defer { isWorking = false }

        let db = Firestore.firestore()
        let batch = db.batch()
        let calendar = Calendar.current
        let now = Date.now
        let listingRef = db.collection(FirestoreCollections.listings).document()
        let title = "Pottery for Beginners (test)"

        batch.setData([
            "providerId": "test-provider",
            "providerName": "Clay Studio Bahrain",
            "title": title,
            "category": "Pottery",
            "description": "Test activity for trying out the booking flow.",
            "pricePerPerson": 15.0,
            "maxGroupSize": 8,
            "locationName": "Clay Studio, A'Ali",
            "latitude": 26.153,
            "longitude": 50.533,
            "photoURLs": [String](),
            "status": "approved",
            "bookingCount": 0,
            "rating": 4.7,
            "reviewCount": 0,
            "createdAt": Timestamp(date: now),
            "submittedAt": Timestamp(date: now)
        ], forDocument: listingRef)

        let plan: [(days: Int, hour: Int, capacity: Int, booked: Int)] = [(2, 10, 8, 2), (2, 16, 8, 8), (4, 13, 6, 0), (7, 18, 10, 3)]
        for item in plan {
            let day = calendar.date(byAdding: .day, value: item.days, to: calendar.startOfDay(for: now)) ?? now
            let start = calendar.date(bySettingHour: item.hour, minute: 0, second: 0, of: day) ?? day
            batch.setData([
                "activityId": listingRef.documentID,
                "activityTitle": title,
                "providerId": "test-provider",
                "startDate": Timestamp(date: start),
                "endDate": Timestamp(date: start.addingTimeInterval(2 * 3600)),
                "capacity": item.capacity,
                "bookedCount": item.booked,
                "waitlistCount": 0
            ], forDocument: db.collection(FirestoreCollections.timeSlots).document())
        }

        do {
            try await batch.commit()
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
#endif
