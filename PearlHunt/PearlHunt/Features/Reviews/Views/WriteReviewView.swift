import SwiftUI
import PhotosUI
import UIKit
import AVFoundation


struct WriteReviewView: View {

    @Environment(\.dismiss)
    private var dismiss

    let listing: ReviewListing
    let existingReview: ActivityReview?
    let hasAttended: Bool
    let characterLimit: Int

    let onSave: @MainActor (Double, String, Data?) async -> Bool

    @State private var rating: Double
    @State private var comment: String
    @State private var photoData: Data?
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var isLoadingPhoto = false
    @State private var photoError = false
    @State private var showPhotoOptions = false
    @State private var showLibrary = false
    @State private var showCamera = false
    @State private var cameraUnavailable = false
    private var cameraUnavailablePopup: some View {

        VStack(spacing: 20) {

            Image(systemName: "exclamationmark.circle")
                .font(.system(
                    size: 32,
                    weight: .medium
                ))
                .foregroundStyle(Color.phBrand)

            Text("Camera unavailable")
                .font(.system(
                    size: 22,
                    weight: .bold,
                    design: .rounded
                ))
                .foregroundStyle(Color.phInk)
                .multilineTextAlignment(.center)

            Text(
                "Use a device with camera access or choose a photo from your library."
            )
            .font(.system(
                size: 15,
                design: .rounded
            ))
            .foregroundStyle(Color.phInk2)
            .multilineTextAlignment(.center)

            PHButton("OK") {

                cameraUnavailable = false
            }
        }
        .padding(24)
        .frame(maxWidth: 340)
        .background(
            Color.phSurface,
            in: RoundedRectangle(
                cornerRadius: 28
            )
        )
        .shadow(
            color: .black.opacity(0.16),
            radius: 20,
            y: 10
        )
        .padding(.horizontal, 24)
    }
    @State private var pendingPhotoAction: String?
    private var photoOptionsSheet: some View {

        VStack(alignment: .leading, spacing: 14) {

            Text("Add a photo")
                .font(.system(
                    size: 20,
                    weight: .semibold,
                    design: .rounded
                ))
                .foregroundStyle(Color.phInk)

            photoOptionButton(
                title: "Take photo",
                icon: "camera"
            ) {

                pendingPhotoAction = "camera"
                showPhotoOptions = false
            }

            photoOptionButton(
                title: "Choose from library",
                icon: "photo.on.rectangle"
            ) {

                pendingPhotoAction = "library"
                showPhotoOptions = false
            }

            HStack(alignment: .top, spacing: 8) {

                Image(systemName: "info.circle")
                    .font(.system(size: 16))

                Text(
                    "Photos are compressed before sending and arrive as a thumbnail."
                )
                .font(.system(
                    size: 13,
                    design: .rounded
                ))
            }
            .foregroundStyle(Color.phInk2)

            Button {

                pendingPhotoAction = nil
                showPhotoOptions = false

            } label: {

                Text("Cancel")
                    .font(.system(
                        size: 16,
                        weight: .semibold,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phInk)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(
                        Color.phSurface,
                        in: RoundedRectangle(
                            cornerRadius: 12
                        )
                    )
                    .overlay {

                        RoundedRectangle(
                            cornerRadius: 12
                        )
                        .strokeBorder(
                            Color.phInk,
                            lineWidth: 1.5
                        )
                    }
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 12)
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity,
            alignment: .topLeading
        )
        .background(Color.phBackground)
    }

    private func photoOptionButton(
        title: String,
        icon: String,
        action: @escaping () -> Void
    ) -> some View {

        Button(action: action) {

            HStack(spacing: 12) {

                Image(systemName: icon)
                    .font(.system(size: 20))
                    .foregroundStyle(Color.phInk2)
                    .frame(width: 26)

                Text(title)
                    .font(.system(
                        size: 16,
                        weight: .medium,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phInk)

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.phInk3)
            }
            .padding(.horizontal, 14)
            .frame(height: 52)
            .background(
                Color.phSurface,
                in: RoundedRectangle(
                    cornerRadius: 12
                )
            )
            .overlay {

                RoundedRectangle(
                    cornerRadius: 12
                )
                .strokeBorder(
                    Color.phLine,
                    lineWidth: 1
                )
            }
        }
        .buttonStyle(.plain)
    }
    private func openCamera() {

        guard UIImagePickerController
            .isSourceTypeAvailable(.camera) else {

            cameraUnavailable = true
            return
        }

        switch AVCaptureDevice.authorizationStatus(
            for: .video
        ) {

        case .authorized:

            showCamera = true

        case .notDetermined:

            Task {

                let granted =
                    await AVCaptureDevice.requestAccess(
                        for: .video
                    )

                if granted {

                    showCamera = true

                } else {

                    cameraUnavailable = true
                }
            }

        default:

            cameraUnavailable = true
        }
    }

    private func saveCameraPhoto(_ image: UIImage) {

        photoError = false

        let longestSide = max(
            image.size.width,
            image.size.height
        )

        guard longestSide > 0 else {

            photoError = true
            return
        }

        let scale = min(1.0, 1000.0 / longestSide)

        let size = CGSize(
            width: image.size.width * scale,
            height: image.size.height * scale
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1

        let renderer = UIGraphicsImageRenderer(
            size: size,
            format: format
        )

        let resized = renderer.image { _ in

            image.draw(
                in: CGRect(
                    origin: .zero,
                    size: size
                )
            )
        }

        for quality: CGFloat in [0.8, 0.6, 0.4, 0.2] {

            if let data = resized.jpegData(
                compressionQuality: quality
            ),

            data.count <= ActivityReview.maxPhotoBytes {

                photoData = data
                return
            }
        }

        photoError = true
    }
    @State private var showError = false
    @State private var isSubmitting = false

    @FocusState private var editorFocused: Bool

    init(
        listing: ReviewListing,
        existingReview: ActivityReview? = nil,
        hasAttended: Bool,
        characterLimit: Int = 500,
        onSave: @escaping @MainActor (Double, String, Data?) async -> Bool
    ) {

        self.listing = listing
        self.existingReview = existingReview
        self.hasAttended = hasAttended
        self.characterLimit = characterLimit
        self.onSave = onSave

        _rating = State(
            initialValue:
                existingReview?.rating ?? 0
        )

        _comment = State(
            initialValue:
                existingReview?.comment ?? ""
        )

        _photoData = State(
            initialValue: existingReview?.photoData
        )
    }

    // MARK: - Validation

    private var canSubmit: Bool {

        (0.5...5.0).contains(rating)
        && (rating * 2).rounded() == rating * 2
        && !comment.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).isEmpty
        && comment.count <= characterLimit
        && (hasAttended || existingReview != nil)
        && !isLoadingPhoto
        && !isSubmitting
    }

    // MARK: - Body

    var body: some View {

        VStack(spacing: 0) {

            ReviewHeader(
                title: existingReview == nil
                    ? "Write a review"
                    : "Edit review",
                onBack: {
                    dismiss()
                }
            )

            ScrollView {

                VStack(
                    alignment: .leading,
                    spacing: 20
                ) {

                    activityCard

                    ratingSelector

                    reviewEditor

                    photoSection

                    if showError {

                        Text(
                            "Unable to save your review."
                        )
                        .font(.system(size: 13))
                        .foregroundStyle(Color.phBrand)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)

            PHButton(
                existingReview == nil
                    ? "Submit review"
                    : "Save changes",
                // Uploading a photo to Cloudinary can take a few seconds.
                isLoading: isSubmitting
            ) {

                editorFocused = false

                guard !isSubmitting else { return }

                let submittedRating = rating
                let submittedComment = comment
                let submittedPhoto = photoData
                let saveAction = onSave

                isSubmitting = true

                Task { @MainActor in

                    let success = await saveAction(
                        submittedRating,
                        submittedComment,
                        submittedPhoto
                    )

                    isSubmitting = false

                    if success {

                        dismiss()

                    } else {

                        showError = true
                    }
                }
            }
            .disabled(!canSubmit)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
        }
        .disabled(isSubmitting)
        .interactiveDismissDisabled(isSubmitting)
        .phScreenBackground()
        .overlay {

            if cameraUnavailable {

                ZStack {

                    Color.black.opacity(0.45)
                        .ignoresSafeArea()

                    cameraUnavailablePopup
                }
            }
        }
    }

    // MARK: - Activity Card

    private var activityCard: some View {

        HStack(spacing: 12) {

            Image(systemName: "calendar")
                .font(.system(size: 24))
                .foregroundStyle(Color.phInk2)
                .frame(width: 60, height: 60)
                .background(
                    Color.phSand,
                    in: RoundedRectangle(
                        cornerRadius: 12
                    )
                )

            VStack(
                alignment: .leading,
                spacing: 6
            ) {

                Text(listing.title)
                    .font(.system(
                        size: 16,
                        weight: .medium,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phInk)

                if hasAttended {

                    Label(
                        "You attended this activity",
                        systemImage: "checkmark.circle"
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(Color.phSuccess)
                }
            }

            Spacer(minLength: 0)
        }
        .reviewCardStyle()
    }

    // MARK: - Rating Selector

    private var ratingSelector: some View {

        VStack(spacing: 12) {

            Text("YOUR RATING")
                .font(.system(
                    size: 12,
                    weight: .medium,
                    design: .rounded
                ))
                .foregroundStyle(Color.phInk2)

            HStack(spacing: 8) {

                ForEach(1...5, id: \.self) { star in

                    ZStack {

                        ReviewRatingStar(
                            fill: rating - Double(star - 1),
                            size: 32
                        )

                        HStack(spacing: 0) {

                            // Half Star

                            Button {

                                rating = Double(star) - 0.5
                                showError = false

                            } label: {

                                Color.clear
                                    .frame(
                                        width: 22,
                                        height: 44
                                    )
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(
                                "\((Double(star) - 0.5).formatted()) stars"
                            )

                            // Full Star

                            Button {

                                rating = Double(star)
                                showError = false

                            } label: {

                                Color.clear
                                    .frame(
                                        width: 22,
                                        height: 44
                                    )
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(
                                "\(star) stars"
                            )
                        }
                    }
                    .frame(width: 44, height: 44)
                }
            }

            Text(
                String(format: "%.1f", rating)
                + " / 5"
            )
            .font(.system(
                size: 18,
                weight: .semibold,
                design: .rounded
            ))
            .foregroundStyle(Color.phInk)
        }
        .frame(maxWidth: .infinity)
        .reviewCardStyle()
    }

    // MARK: - Review Editor

    private var reviewEditor: some View {

        VStack(
            alignment: .leading,
            spacing: 8
        ) {

            Text("Your review")
                .font(.system(
                    size: 15,
                    weight: .medium,
                    design: .rounded
                ))
                .foregroundStyle(Color.phInk)

            ZStack(alignment: .topLeading) {

                if comment.isEmpty {

                    Text(
                        "Share what other explorers should know…"
                    )
                    .font(.system(
                        size: 14,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phInk3)
                    .padding(12)
                    .allowsHitTesting(false)
                }

                TextEditor(text: $comment)
                    .font(.system(
                        size: 14,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phInk)
                    .scrollContentBackground(.hidden)
                    .padding(6)
                    .focused($editorFocused)
                    .onChange(of: comment) {

                        if comment.count >
                            characterLimit {

                            comment = String(
                                comment.prefix(
                                    characterLimit
                                )
                            )
                        }

                        showError = false
                    }
            }
            .frame(height: 145)
            .background(
                Color.phSurface,
                in: RoundedRectangle(
                    cornerRadius: 12
                )
            )
            .overlay {

                RoundedRectangle(
                    cornerRadius: 12
                )
                .strokeBorder(
                    editorFocused
                        ? Color.phInk
                        : Color.phLine,
                    lineWidth: 1.5
                )
            }

            Text(
                "\(comment.count) / \(characterLimit)"
            )
            .font(.system(size: 12))
            .foregroundStyle(Color.phInk2)
            .frame(
                maxWidth: .infinity,
                alignment: .trailing
            )
        }
    }

    // MARK: - Photo Section

    private var photoSection: some View {

        VStack(alignment: .leading, spacing: 10) {

            HStack(alignment: .top, spacing: 12) {

                Button {

                    showPhotoOptions = true

                } label: {

                    HStack(spacing: 10) {

                        ZStack {

                            RoundedRectangle(cornerRadius: 14)
                                .fill(Color.phSand)

                            RoundedRectangle(cornerRadius: 14)
                                .strokeBorder(
                                    Color.phInk3,
                                    style: StrokeStyle(
                                        lineWidth: 1,
                                        dash: [6, 4]
                                    )
                                )

                            Image(
                                systemName: photoData == nil
                                    ? "plus"
                                    : "photo"
                            )
                            .font(.system(
                                size: 20,
                                weight: .medium
                            ))
                            .foregroundStyle(Color.phInk2)
                        }
                        .frame(
                            width: photoData == nil ? 72 : 54,
                            height: photoData == nil ? 72 : 54
                        )

                        Text(
                            photoData == nil
                                ? "Add a photo (optional)"
                                : "Change photo"
                        )
                        .font(.system(
                            size: 14,
                            design: .rounded
                        ))
                        .foregroundStyle(Color.phInk2)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isLoadingPhoto)

                Spacer(minLength: 0)

                if let photoData,
                   let image = UIImage(data: photoData) {

                    ZStack(alignment: .topTrailing) {

                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 150, height: 100)
                            .clipped()
                            .clipShape(
                                RoundedRectangle(cornerRadius: 12)
                            )

                        Button {

                            selectedPhoto = nil
                            self.photoData = nil
                            photoError = false
                            isLoadingPhoto = false

                        } label: {

                            Image(systemName: "xmark")
                                .font(.system(
                                    size: 10,
                                    weight: .semibold
                                ))
                                .foregroundStyle(Color.phInk)
                                .frame(width: 22, height: 22)
                                .background(
                                    Color.phSurface,
                                    in: Circle()
                                )
                        }
                        .padding(6)
                    }
                }
            }

            if isLoadingPhoto {

                ProgressView("Loading photo…")
                    .font(.system(size: 12))
            }

            if photoError {

                Text("Unable to load the photo.")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.phBrand)
            }
        }
        .sheet(
            isPresented: $showPhotoOptions,
            onDismiss: {

                let action = pendingPhotoAction
                pendingPhotoAction = nil

                if action == "camera" {

                    openCamera()

                } else if action == "library" {

                    showLibrary = true
                }
            }
        ) {

            photoOptionsSheet
                .presentationDetents([.height(340)])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(28)
                .presentationBackground(Color.phBackground)
        }
        .photosPicker(
            isPresented: $showLibrary,
            selection: $selectedPhoto,
            matching: .images
        )
        .fullScreenCover(isPresented: $showCamera) {

            ReviewCameraPicker(
                onCapture: { image in

                    selectedPhoto = nil
                    saveCameraPhoto(image)
                    showCamera = false
                },
                onCancel: {

                    showCamera = false
                }
            )
            .ignoresSafeArea()
        }
        .task(id: selectedPhoto) {

            guard let item = selectedPhoto else {
                isLoadingPhoto = false
                return
            }

            await loadPhoto(item)
        }
    }
    // MARK: - Load Photo

    private func loadPhoto(
        _ item: PhotosPickerItem
    ) async {

        isLoadingPhoto = true
        photoError = false

        defer {

            if selectedPhoto == item {
                isLoadingPhoto = false
            }
        }

        do {

            guard let data = try await item.loadTransferable(
                type: Data.self
            ),

            let image = UIImage(data: data)

            else {

                if !Task.isCancelled {
                    photoError = true
                }

                return
            }

            guard !Task.isCancelled,
                  selectedPhoto == item else {
                return
            }

            let longestSide = max(
                image.size.width,
                image.size.height
            )

            guard longestSide > 0 else {
                photoError = true
                return
            }

            let scale = min(
                1.0,
                1000.0 / longestSide
            )

            let newSize = CGSize(
                width: image.size.width * scale,
                height: image.size.height * scale
            )

            let format = UIGraphicsImageRendererFormat()
            format.scale = 1

            let renderer = UIGraphicsImageRenderer(
                size: newSize,
                format: format
            )

            let resizedImage = renderer.image { _ in

                image.draw(
                    in: CGRect(
                        origin: .zero,
                        size: newSize
                    )
                )
            }

            for quality: CGFloat in [0.8, 0.6, 0.4, 0.2] {

                if let jpegData = resizedImage.jpegData(
                    compressionQuality: quality
                ),

                jpegData.count <=
                    ActivityReview.maxPhotoBytes {

                    photoData = jpegData

                    return
                }
            }

            photoError = true

        } catch {

            if !Task.isCancelled {
                photoError = true
            }
        }
    }
}
