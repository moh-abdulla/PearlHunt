import Foundation
import Observation
import PhotosUI
import SwiftUI

@MainActor
@Observable
final class NewEntryViewModel {
    var title = ""
    var category = HobbyEntry.categories[0]
    var date = Date.now
    var notes = ""
    var visibility: EntryVisibility = .friends
    var photoItem: PhotosPickerItem?

    private(set) var photoData: Data?
    var titleError: String?
    var notesError: String?
    var photoError: String?
    var errorMessage: String?
    private(set) var isSaving = false
    private(set) var isLoadingPhoto = false
    private var hasLoadedDefault = false

    // what the form started with, to know if there's something to lose when they tap Cancel
    private let startTitle: String
    private let startNotes: String
    private let startPhotoURL: String?

    private let service = HobbyLogService()
    private let maxPhotoBytes = 10_000_000

    // set when editing an entry that already exists
    let existingEntry: HobbyEntry?
    // set when logging a past booking with "Add to log" on My bookings
    let bookingId: String?
    // the photo the entry already has on cloudinary, kept unless it's removed or replaced
    private(set) var existingPhotoURL: String?
    private(set) var bookingNote: String?

    init() {
        existingEntry = nil
        bookingId = nil
        startTitle = ""
        startNotes = ""
        startPhotoURL = nil
    }

    init(editing entry: HobbyEntry) {
        existingEntry = entry
        bookingId = entry.bookingId
        startTitle = entry.title
        startNotes = entry.notes
        startPhotoURL = entry.photoURL
        title = entry.title
        category = entry.category
        date = entry.date
        notes = entry.notes
        visibility = entry.visibility
        existingPhotoURL = entry.photoURL
    }

    // fills in what the booking already knows, so only a photo and notes are left
    init(booking: Booking) {
        existingEntry = nil
        bookingId = booking.id
        startTitle = booking.activityTitle
        startNotes = ""
        startPhotoURL = nil
        title = booking.activityTitle
        category = HobbyEntry.categories.contains(booking.activityCategory)
            ? booking.activityCategory : HobbyEntry.categories[0]
        date = min(booking.startDate, .now)
        bookingNote = "From your booking on \(booking.dateText) with \(booking.providerName)."
    }

    var isEditing: Bool {
        existingEntry != nil
    }

    var hasUnsavedChanges: Bool {
        title != startTitle || notes != startNotes || photoItem != nil || existingPhotoURL != startPhotoURL
    }

    // new entries start with the visibility picked in Settings > Privacy & visibility (F5).
    // it's left alone if they've already changed it here
    func loadDefaultVisibility(userId: String?) async {
        guard !isEditing, !hasLoadedDefault, let userId else { return }
        hasLoadedDefault = true
        let before = visibility
        let privacy = await UserService().preferences(uid: userId, group: "privacy")
        guard visibility == before,
              let saved = privacy["hobbyLogDefault"] as? String,
              let choice = EntryVisibility(privacySetting: saved) else { return }
        visibility = choice
    }

    // it loads the picked photo and shrinks it to a jpeg before the upload
    func loadPhoto() async {
        photoError = nil
        guard let picked = photoItem else {
            photoData = nil
            isLoadingPhoto = false
            return
        }
        isLoadingPhoto = true
        let raw = try? await picked.loadTransferable(type: Data.self)
        // they picked another photo or removed it while this one was loading
        guard picked == photoItem else { return }
        isLoadingPhoto = false
        guard let raw else {
            photoData = nil
            photoError = "Couldn't load that photo. Try another one."
            return
        }
        if let image = UIImage(data: raw), let jpeg = image.jpegData(compressionQuality: 0.7) {
            photoData = jpeg
        } else {
            photoData = raw
        }
        if let photoData, photoData.count > maxPhotoBytes {
            photoError = "Photo is too large. The maximum is 10 MB."
        }
    }

    func removePhoto() {
        photoItem = nil
        photoData = nil
        photoError = nil
        existingPhotoURL = nil
    }

    func save(userId: String?) async -> HobbyEntry? {
        errorMessage = nil
        guard validate() else { return nil }
        guard let userId else {
            errorMessage = "You need to be signed in to save an entry."
            return nil
        }

        isSaving = true
        defer { isSaving = false }

        do {
            // a new photo replaces the old one, otherwise the old one stays
            var photoURL = existingPhotoURL
            if let photoData {
                photoURL = try await CloudinaryService.shared.uploadImage(photoData, folder: "hobbylog").absoluteString
            }

            if var updated = existingEntry {
                updated.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
                updated.category = category
                updated.date = date
                updated.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
                updated.photoURL = photoURL
                updated.visibility = visibility
                try await service.updateEntry(updated)
                return updated
            }

            let entry = HobbyEntry(
                id: nil,
                userId: userId,
                title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                category: category,
                date: date,
                notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                photoURL: photoURL,
                visibility: visibility,
                bookingId: bookingId,
                createdAt: .now
            )
            return try await service.addEntry(entry)
        } catch {
            errorMessage = "Couldn't save the entry. \(error.localizedDescription)"
            return nil
        }
    }

    private func validate() -> Bool {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedTitle.isEmpty {
            titleError = "Give your entry a title."
        } else if trimmedTitle.count > HobbyEntry.titleLimit {
            titleError = "The title must be \(HobbyEntry.titleLimit) characters or less."
        } else {
            titleError = nil
        }
        notesError = notes.count > HobbyEntry.notesLimit
            ? "Notes must be \(HobbyEntry.notesLimit) characters or less." : nil
        return titleError == nil && notesError == nil && photoError == nil
    }
}
