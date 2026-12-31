import Foundation
import Observation
import SwiftUI
import UIKit
import PhotosUI

@MainActor
@Observable
final class F8HighlightViewModel {
    var event = ""
    var caption = ""
    var selections: [PhotosPickerItem] = []
    var photos: [Data] = []
    var loading = false
    var photoError = false
    var publishing = false
    var publishError: String?

    var valid: Bool {

        !event.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).isEmpty

        && !caption.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).isEmpty

        && caption.count <= f8HighlightLimit

        && !photos.isEmpty

        && !loading
        && !publishing
    }

    func publish(
        onPublish: @escaping @MainActor @Sendable (String, String, [Data]) async throws -> Void,
        onSuccess: @escaping @MainActor () -> Void
    ) {
        guard valid else {
            return
        }

        let eventName = event.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        let text = caption.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        let selectedPhotos = photos

        publishing = true
        publishError = nil

        Task { @MainActor in

            defer { publishing = false }

            do {
                try await onPublish(
                    eventName,
                    text,
                    selectedPhotos
                )

                onSuccess()

            } catch {
                publishError = error.localizedDescription
            }
        }
    }

    func loadPhotos(_ items: [PhotosPickerItem]) {
        loading = true
        photoError = false

        Task { @MainActor in

            var loaded: [Data] = []

            for item in items {

                if let raw = try? await item.loadTransferable(
                    type: Data.self
                ),
                let image = UIImage(data: raw),
                let data = image.jpegData(
                    compressionQuality: 0.65
                ) {

                    loaded.append(data)
                }
            }

            guard selections == items else {
                return
            }

            photos = loaded

            photoError = loaded.count != items.count

            loading = false
        }
    }
}
