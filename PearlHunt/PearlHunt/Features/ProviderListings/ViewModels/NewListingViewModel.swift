import Foundation
import MapKit
import Observation
import UIKit

/// A time slot being added in the listing form, before it's saved as a `ListingSlot`.
struct SlotDraft: Identifiable, Hashable {
    var id = UUID()
    var start: Date
    var end: Date
    var capacity: Int
}

/// A photo picked in step 2, kept as data until it's uploaded to Cloudinary on submit.
struct PhotoDraft: Identifiable {
    let id = UUID()
    let data: Data
    let image: UIImage
}

/// Holds everything typed into the four-step New listing form and checks each step.
@MainActor
@Observable
final class NewListingViewModel {
    static let maxDescription = 500
    static let maxPhotos = 6

    var step = 1

    // Step 1 · Basics
    var title = ""
    var category: ActivityCategory?
    var description = ""
    var titleTouched = false
    var descriptionTouched = false

    // Step 2 · Price, place & photos
    var priceText = ""
    var locationText = ""
    var priceTouched = false
    var locationTouched = false
    private(set) var coordinate: CLLocationCoordinate2D?
    var photos: [PhotoDraft] = []

    // Step 3 · Dates & time slots (keys are the start of each selected day)
    private(set) var slotsByDay: [Date: [SlotDraft]] = [:]
    var selectedDay: Date?

    private(set) var isSubmitting = false
    var errorMessage: String?

    // MARK: Validation

    var titleError: String? {
        titleTouched && trimmed(title).isEmpty ? "Title is required." : nil
    }

    var descriptionError: String? {
        guard descriptionTouched else { return nil }
        if trimmed(description).isEmpty { return "Description is required." }
        if description.count > Self.maxDescription { return "Keep it under \(Self.maxDescription) characters." }
        return nil
    }

    var price: Double? {
        Double(priceText.replacingOccurrences(of: ",", with: "."))
    }

    var priceError: String? {
        guard priceTouched else { return nil }
        guard let price, price > 0 else { return "Enter a price per person." }
        return nil
    }

    var locationError: String? {
        locationTouched && trimmed(locationText).isEmpty ? "Location is required." : nil
    }

    var isBasicsValid: Bool {
        !trimmed(title).isEmpty && category != nil
            && !trimmed(description).isEmpty && description.count <= Self.maxDescription
    }

    var isPlaceValid: Bool {
        (price ?? 0) > 0 && !trimmed(locationText).isEmpty
    }

    var allSlots: [SlotDraft] {
        slotsByDay.keys.sorted().flatMap { slotsByDay[$0] ?? [] }
    }

    var isDatesValid: Bool { !allSlots.isEmpty }

    var canContinue: Bool {
        switch step {
        case 1: isBasicsValid
        case 2: isPlaceValid
        case 3: isDatesValid && !isSubmitting
        default: true
        }
    }

    // MARK: Step 3 · calendar

    var selectedDays: Set<Date> { Set(slotsByDay.keys) }

    var slotsForSelectedDay: [SlotDraft] {
        guard let selectedDay else { return [] }
        return slotsByDay[selectedDay] ?? []
    }

    /// Tapping a day adds it (with a default 10:00–12:00 slot) and selects it.
    /// Tapping the selected day again removes it.
    func toggleDay(_ day: Date) {
        let key = Calendar.current.startOfDay(for: day)
        if selectedDay == key {
            slotsByDay[key] = nil
            selectedDay = slotsByDay.keys.sorted().first
        } else if slotsByDay[key] != nil {
            selectedDay = key
        } else {
            slotsByDay[key] = [defaultSlot(on: key)]
            selectedDay = key
        }
    }

    func addSlot(_ slot: SlotDraft) {
        guard let selectedDay else { return }
        slotsByDay[selectedDay, default: []].append(slot)
        slotsByDay[selectedDay]?.sort { $0.start < $1.start }
    }

    func updateSlot(_ slot: SlotDraft) {
        guard let selectedDay, let index = slotsByDay[selectedDay]?.firstIndex(where: { $0.id == slot.id }) else { return }
        slotsByDay[selectedDay]?[index] = slot
        slotsByDay[selectedDay]?.sort { $0.start < $1.start }
    }

    func removeSlot(_ slot: SlotDraft) {
        guard let selectedDay else { return }
        slotsByDay[selectedDay]?.removeAll { $0.id == slot.id }
    }

    /// A suggested next slot for the selected day: two hours after the last one.
    func suggestedSlot() -> SlotDraft {
        guard let selectedDay else { return defaultSlot(on: Calendar.current.startOfDay(for: .now)) }
        if let last = slotsForSelectedDay.last {
            let start = last.end.addingTimeInterval(3600)
            return SlotDraft(start: start, end: start.addingTimeInterval(2 * 3600), capacity: last.capacity)
        }
        return defaultSlot(on: selectedDay)
    }

    private func defaultSlot(on day: Date) -> SlotDraft {
        let start = Calendar.current.date(bySettingHour: 10, minute: 0, second: 0, of: day) ?? day
        return SlotDraft(start: start, end: start.addingTimeInterval(2 * 3600), capacity: 8)
    }

    // MARK: Step 2 · location lookup

    /// Looks up the typed area (e.g. "Seef, Manama") to place the pin on the map preview.
    func lookUpLocation() async {
        let query = trimmed(locationText)
        guard !query.isEmpty else {
            coordinate = nil
            return
        }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query + ", Bahrain"
        request.region = MKCoordinateRegion(center: .bahrain, span: MKCoordinateSpan(latitudeDelta: 0.6, longitudeDelta: 0.6))
        if let item = try? await MKLocalSearch(request: request).start().mapItems.first {
            coordinate = item.location.coordinate
        }
    }

    // MARK: Submit

    /// Uploads the photos, saves the listing as Pending with its slots, and moves to step 4.
    func submit(store: ProviderStore) async {
        guard let category, let price else { return }
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        do {
            var photoURLs: [String] = []
            for photo in photos {
                let url = try await CloudinaryService.shared.uploadImage(photo.data, folder: "activities")
                photoURLs.append(url.absoluteString)
            }

            let point = coordinate ?? .bahrain
            let capacity = allSlots.map(\.capacity).max() ?? 8
            let listing = Listing(
                id: nil, providerId: store.providerId, providerName: store.providerName,
                title: trimmed(title), category: category.rawValue, description: trimmed(description),
                pricePerPerson: price, maxGroupSize: capacity,
                locationName: trimmed(locationText), latitude: point.latitude, longitude: point.longitude,
                photoURLs: photoURLs, status: .pending, adminNote: nil, fixItems: nil, reviewedAt: nil,
                bookingCount: 0, rating: 0, reviewCount: 0, createdAt: .now, submittedAt: .now
            )
            let slots = allSlots.map {
                ListingSlot(id: nil, activityId: "", activityTitle: listing.title, providerId: store.providerId,
                            startDate: $0.start, endDate: $0.end, capacity: $0.capacity,
                            bookedCount: 0, waitlistCount: 0)
            }
            try await store.submitNewListing(listing, slots: slots)
            step = 4
        } catch {
            errorMessage = "Couldn't send your listing. \(error.localizedDescription)"
        }
    }

    private func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

extension CLLocationCoordinate2D {
    /// The middle of Bahrain, used when no location has been found yet.
    static let bahrain = CLLocationCoordinate2D(latitude: 26.0667, longitude: 50.5577)
}
