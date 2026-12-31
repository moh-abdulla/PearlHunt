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

extension SlotDraft {
    /// A sensible next session on `day`: 10:00, or an hour after the day's last session, but
    /// never in the past (at least an hour from now, on the hour) and starting by 21:00.
    static func suggested(on day: Date, after existing: [SlotDraft], capacity: Int) -> SlotDraft {
        let calendar = Calendar.current
        var start = calendar.date(bySettingHour: 10, minute: 0, second: 0, of: day) ?? day
        if let lastEnd = existing.map(\.end).max() { start = max(start, lastEnd.addingTimeInterval(3600)) }
        let soonest = calendar.nextDate(after: .now.addingTimeInterval(3600), matching: DateComponents(minute: 0),
                                        matchingPolicy: .nextTime) ?? .now
        start = max(start, soonest)
        let latest = calendar.date(bySettingHour: 21, minute: 0, second: 0, of: day) ?? day
        start = min(start, latest)
        return SlotDraft(start: start, end: start.addingTimeInterval(2 * 3600), capacity: capacity)
    }

    /// True when the session hasn't started and doesn't overlap any of `others`.
    func fits(among others: [SlotDraft]) -> Bool {
        start > .now && !others.contains { $0.id != id && $0.start < end && start < $0.end }
    }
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
    var level: DifficultyLevel?
    var setting: ActivitySetting?
    var description = ""
    var titleTouched = false
    var descriptionTouched = false

    // Step 2 · Price, place & photos
    var priceText = ""
    var locationText = ""
    var priceTouched = false
    var locationTouched = false
    private(set) var coordinate: CLLocationCoordinate2D?
    /// True after a lookup that found nothing, so the provider is asked to be more specific.
    private(set) var locationNotFound = false
    var photos: [PhotoDraft] = []

    // Step 3 · Dates & time slots (keys are the start of each selected day)
    private(set) var slotsByDay: [Date: [SlotDraft]] = [:]
    var selectedDay: Date?

    private(set) var isSubmitting = false
    var errorMessage: String?

    // MARK: Validation

    static let minTitle = 3

    var titleError: String? {
        guard titleTouched else { return nil }
        if trimmed(title).isEmpty { return "Title is required." }
        if trimmed(title).count < Self.minTitle { return "Use at least \(Self.minTitle) characters." }
        return nil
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
        guard locationTouched else { return nil }
        if trimmed(locationText).isEmpty { return "Location is required." }
        if locationNotFound { return "We couldn't find this place in Bahrain. Add the area, e.g. \"Studio name, Seef\"." }
        return nil
    }

    var isBasicsValid: Bool {
        trimmed(title).count >= Self.minTitle && category != nil && level != nil && setting != nil
            && !trimmed(description).isEmpty && description.count <= Self.maxDescription
    }

    /// The place has to be found on the map, otherwise Explorers would see it in the wrong spot.
    var isPlaceValid: Bool {
        (price ?? 0) > 0 && !trimmed(locationText).isEmpty && coordinate != nil
    }

    var allSlots: [SlotDraft] {
        slotsByDay.keys.sorted().flatMap { slotsByDay[$0] ?? [] }
    }

    var isDatesValid: Bool { !allSlots.isEmpty && datesProblem == nil }

    /// Why the dates can't be sent yet: a session that has already started, or two that overlap.
    var datesProblem: String? {
        let slots = allSlots
        if let past = slots.first(where: { $0.start <= .now }) {
            return "The \(ProviderDateFormat.shortDate(past.start)) \(ProviderDateFormat.time(past.start)) session has already started. Change or remove it."
        }
        if let clash = slots.first(where: { !$0.fits(among: slots) }) {
            return "Two sessions overlap on \(ProviderDateFormat.shortDate(clash.start)). Change one of them."
        }
        return nil
    }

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
            // A suggested session only if one still fits that day (today may be nearly over).
            let suggestion = SlotDraft.suggested(on: key, after: [], capacity: 8)
            slotsByDay[key] = suggestion.start > .now ? [suggestion] : []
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

    /// A suggested next slot for the selected day: an hour after the last one, never in the past.
    func suggestedSlot() -> SlotDraft {
        let day = selectedDay ?? Calendar.current.startOfDay(for: .now)
        return SlotDraft.suggested(on: day, after: slotsForSelectedDay, capacity: slotsForSelectedDay.last?.capacity ?? 8)
    }

    // MARK: Step 2 · location lookup

    /// Looks up the typed area (e.g. "Seef, Manama") to place the pin on the map preview.
    func lookUpLocation() async {
        let query = trimmed(locationText)
        guard !query.isEmpty else {
            coordinate = nil
            locationNotFound = false
            return
        }
        if let point = await Self.findPlace(query) {
            coordinate = point
            locationNotFound = false
        } else {
            coordinate = nil
            locationNotFound = true
        }
    }

    /// Looks a typed place up in Bahrain. When Maps can't match it, it answers with the whole
    /// country ("Bahrain"); that's treated as not found so the pin isn't dropped in the desert.
    /// "Clay Studio, A'Ali" often isn't on Maps, so the area after the last comma ("A'Ali") is tried next.
    /// Places that Maps finds only outside Bahrain ("Eiffel Tower, Paris") are refused, otherwise the
    /// ", Bahrain" search below would drop the pin on some loosely matching place in Bahrain.
    static func findPlace(_ query: String) async -> CLLocationCoordinate2D? {
        if await isOnlyOutsideBahrain(query) { return nil }
        if let point = await search(query) { return point }
        guard let area = query.split(separator: ",").last.map({ $0.trimmingCharacters(in: .whitespaces) }),
              !area.isEmpty, area != query else { return nil }
        return await search(area)
    }

    /// True when the typed text (without ", Bahrain") matches places, but none of them are in Bahrain.
    private static func isOnlyOutsideBahrain(_ query: String) async -> Bool {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.region = MKCoordinateRegion(center: .bahrain, span: MKCoordinateSpan(latitudeDelta: 0.6, longitudeDelta: 0.6))
        let items = (try? await MKLocalSearch(request: request).start().mapItems) ?? []
        return !items.isEmpty && !items.contains { isInBahrain($0.location.coordinate) }
    }

    private static func isInBahrain(_ point: CLLocationCoordinate2D) -> Bool {
        (25.5...26.4).contains(point.latitude) && (50.3...50.85).contains(point.longitude)
    }

    private static func search(_ query: String) async -> CLLocationCoordinate2D? {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query + ", Bahrain"
        request.region = MKCoordinateRegion(center: .bahrain, span: MKCoordinateSpan(latitudeDelta: 0.6, longitudeDelta: 0.6))
        let items = (try? await MKLocalSearch(request: request).start().mapItems) ?? []
        // Only places inside Bahrain (Maps sometimes answers with a same-named place in Doha),
        // and not the country itself.
        let item = items.first { item in
            let name = (item.name ?? "").trimmingCharacters(in: .whitespaces).lowercased()
            let point = item.location.coordinate
            return name != "bahrain" && name != "kingdom of bahrain" && isInBahrain(point)
        }
        return item?.location.coordinate
    }

    // MARK: Submit

    /// Uploads the photos, saves the listing as Pending with its slots, and moves to step 4.
    func submit(store: ProviderStore) async {
        guard let category, let price, let coordinate else { return }
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        do {
            var photoURLs: [String] = []
            for photo in photos {
                let url = try await CloudinaryService.shared.uploadImage(photo.data, folder: "activities")
                photoURLs.append(url.absoluteString)
            }

            let point = coordinate
            let capacity = allSlots.map(\.capacity).max() ?? 8
            let listing = Listing(
                id: nil, providerId: store.providerId, providerName: store.providerName,
                title: trimmed(title), category: category.rawValue, description: trimmed(description),
                pricePerPerson: price, maxGroupSize: capacity,
                locationName: trimmed(locationText), latitude: point.latitude, longitude: point.longitude,
                photoURLs: photoURLs, status: .pending, adminNote: nil, fixItems: nil, reviewedAt: nil,
                bookingCount: 0, rating: 0, reviewCount: 0, createdAt: .now, submittedAt: .now,
                difficulty: level?.rawValue,
                // How long a session lasts, from the first one (Explorers see "2 hours").
                durationMinutes: allSlots.first.map { Int($0.end.timeIntervalSince($0.start) / 60) },
                setting: setting?.rawValue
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
