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

    private let service = HobbyLogService()
    private let maxPhotoBytes = 10_000_000

    // it loads the picked photo and shrinks it to a jpeg before the upload
    func loadPhoto() async {
        photoError = nil
        guard let photoItem else {
            photoData = nil
            return
        }
        guard let raw = try? await photoItem.loadTransferable(type: Data.self) else {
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
            var photoURL: String?
            if let photoData {
                photoURL = try await CloudinaryService.shared.uploadImage(photoData, folder: "hobbylog").absoluteString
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
                bookingId: nil,
                createdAt: .now
            )
            return try await service.addEntry(entry)
        } catch {
            errorMessage = "Couldn't save the entry. \(error.localizedDescription)"
            return nil
        }
    }

    private func validate() -> Bool {
        titleError = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Give your entry a title." : nil
        notesError = notes.count > HobbyEntry.notesLimit
            ? "Notes must be \(HobbyEntry.notesLimit) characters or less." : nil
        return titleError == nil && notesError == nil && photoError == nil
    }
}
