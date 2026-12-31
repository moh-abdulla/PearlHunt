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

    func canEditContent(at date: Date = .now) -> Bool {
        F8CommentThreadLogic.canEdit(post.createdAt, now: date)
    }

    private var visibilityChanged: Bool {
        !post.isHighlight && visibility != post.tag
            && ["Public", "Friends only"].contains(visibility)
    }

    func canSave(at date: Date = .now) -> Bool {
        guard !saving, !loadingPhotos else { return false }

        if !canEditContent(at: date) {
            return visibilityChanged
        }

        return (post.isHighlight ? (1...3).contains(photoCount) : photoCount <= 3)
            && caption.count <= captionLimit
            && (!post.isHighlight || !caption.trimmingCharacters(
                in: .whitespacesAndNewlines
            ).isEmpty)
    }

    func save(session: SessionStore, onSave: @escaping @MainActor (F8Post) -> Void) {

        guard canSave() else { return }

        guard let uid = session.currentUser?.id, post.authorID == uid else {
            saveError = "You cannot edit this post."
            return
        }

        let contentAllowed = canEditContent()
        let text = caption.trimmingCharacters(in: .whitespacesAndNewlines)
        let requestedVisibility = visibility
        let changeVisibility = visibilityChanged

        let changeContent = contentAllowed && (
            text != post.caption ||
            (existingURLs != (post.highlightPhotoURLs ?? []) || !newPhotos.isEmpty)
        )

        saving = true

        Task { @MainActor in

            defer { saving = false }

            do {
                var updated = post

                if changeContent {

                    guard canEditContent() else {
                        saveError = "The five-minute editing period has ended."
                        return
                    }

                    if existingURLs != (post.highlightPhotoURLs ?? []) || !newPhotos.isEmpty {
                        while let photo = newPhotos.first {

                            guard canEditContent() else {
                                saveError = "The five-minute editing period has ended."
                                return
                            }

                            let url = try await F8CommunityService.uploadPhoto(photo)

                            existingURLs.append(url)
                            newPhotos.removeFirst()
                        }

                        updated.highlightPhotoURLs = existingURLs
                    }

                    guard session.currentUser?.id == uid else { return }

                    updated.caption = text
                    updated.edited = true

                    if changeVisibility {
                        updated.tag = requestedVisibility
                    }

                    try await F8CommunityService.updatePost(updated)

                } else if changeVisibility {

                    guard session.currentUser?.id == uid else { return }

                    updated.tag = requestedVisibility

                    try await F8CommunityService.updatePostVisibility(updated)
                }

                guard session.currentUser?.id == uid else { return }

                onSave(updated)

            } catch {
                saveError = error.localizedDescription
            }
        }
    }

    func loadPhotos(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty, canEditContent() else { return }

        loadingPhotos = true

        Task { @MainActor in

            defer {
                loadingPhotos = false
                photoSelections = []
            }

            for item in items {

                guard photoCount < 3, canEditContent() else { break }

                if let raw = try? await item.loadTransferable(
                    type: Data.self
                ),
                let image = UIImage(data: raw),
                let data = image.jpegData(
                    compressionQuality: 0.65
                ) {

                    if canEditContent() { newPhotos.append(data) }
                }
            }
        }
    }
}
