import Foundation
import Observation
import SwiftUI
import PhotosUI
import UIKit

@MainActor
@Observable
final class F8EditPostViewModel {
    let post: F8Post

    init(post: F8Post) {
        self.post = post
        caption = post.caption
        visibility = post.tag
        existingURLs = post.highlightPhotoURLs ?? []
    }

    var caption: String
    var visibility: String
    var existingURLs: [String]
    var newPhotos: [Data] = []
    var photoSelections: [PhotosPickerItem] = []
    var loadingPhotos = false
    var saving = false
    var saveError: String?

    var photoCount: Int {
        existingURLs.count + newPhotos.count
    }

    var captionLimit: Int {
        post.isHighlight ? f8HighlightLimit : f8TextLimit
    }

    var canSave: Bool {
        !saving
        && !loadingPhotos
        && (!post.isHighlight || (1...3).contains(photoCount))
        && caption.count <= captionLimit
        && (!post.isHighlight || !caption.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).isEmpty)
    }

    func save(session: SessionStore, onSave: @escaping @MainActor (F8Post) -> Void) {
        guard canSave else { return }

        saving = true

        let text = caption.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        Task { @MainActor in

            defer { saving = false }

            do {

                if post.isHighlight {

                    while let photo = newPhotos.first {

                        let url = try await F8CommunityService.uploadPhoto(photo)
                        existingURLs.append(url)
                        newPhotos.removeFirst()
                    }
                }

                guard let uid = session.currentUser?.id,
                      post.authorID == uid else {

                    throw NSError(
                        domain: "F8Edit",
                        code: 1,
                        userInfo: [
                            NSLocalizedDescriptionKey:
                                "You cannot edit this post."
                        ]
                    )
                }

                var updated = post

                updated.caption = text

                if post.isHighlight {

                    updated.highlightPhotoURLs = existingURLs

                } else {

                    updated.tag = visibility
                }

                updated.edited = true

                try await F8CommunityService.updatePost(updated)

                guard session.currentUser?.id == uid else {
                    return
                }

                onSave(updated)

            } catch {
                saveError = error.localizedDescription
            }
        }
    }

    func loadPhotos(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }

        loadingPhotos = true

        Task { @MainActor in

            defer {
                loadingPhotos = false
                photoSelections = []
            }

            for item in items {

                guard photoCount < 3 else { break }

                if let raw = try? await item.loadTransferable(
                    type: Data.self
                ),
                let image = UIImage(data: raw),
                let data = image.jpegData(
                    compressionQuality: 0.65
                ) {

                    newPhotos.append(data)
                }
            }
        }
    }
}
