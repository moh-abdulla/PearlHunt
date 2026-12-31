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

        && (1...3).contains(photos.count)
        && selections.isEmpty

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

        guard !items.isEmpty,
              !loading,
              !publishing,
              photos.count < 3 else { return }

        loading = true
        photoError = false

        Task { @MainActor in

            defer {
                selections = []
                loading = false
            }

            for item in items where photos.count < 3 {

                do {
                    guard let raw = try await item.loadTransferable(
                        type: Data.self
                    ),
                    let image = UIImage(data: raw),
                    let bytes = image.jpegData(
                        compressionQuality: 0.65
                    ) else {

                        photoError = true
                        continue
                    }

                    photos.append(bytes)

                } catch {
                    photoError = true
                }
            }
        }
    }

}
