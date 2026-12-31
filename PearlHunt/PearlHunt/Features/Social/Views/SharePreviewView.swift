import SwiftUI
import UIKit
import UniformTypeIdentifiers
import PhotosUI

// MARK: - Share Preview

struct F8ActivityImage: View {
    let category: String
    let photoURL: String?
    let height: CGFloat

    var body: some View {
        ZStack {
            Color.phSand
            if let photoURL, let url = URL(string: photoURL) {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    CategoryThumbnail(category: category, size: 86)
                }
            } else {
                CategoryThumbnail(category: category, size: 86)
            }
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .clipped()
        .contentShape(Rectangle())
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

struct F8EntryPicker: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var model = F8EntryPickerViewModel()
    @State private var selectedEntry: HobbyEntry?

    let onPublish: @MainActor (HobbyEntry, String, String, [Data]) async throws -> Void

    var body: some View {
        Group {
            if let entry = selectedEntry {
                F8SharePreview(entry: entry, onBack: {
                    selectedEntry = nil
                }) { caption, visibility, photos in
                    try await onPublish(entry, caption, visibility, photos)
                }
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        F8PageHeader(title: "Share an experience") {
                            dismiss()
                        }

                        if model.loading {
                            ProgressView().frame(maxWidth: .infinity)
                        } else if model.failed {
                            Text("Could not load your Hobby Log.")
                            F8ActionButton(title: "Try again") {
                                Task { await model.loadEntries(session: session) }
                            }
                        } else if model.entries.isEmpty {
                            Text("No entries yet. Add an activity in your Hobby Log first.")
                                .foregroundStyle(Color.phInk2)
                        } else {
                            ForEach(model.entries) { entry in
                                Button {
                                    selectedEntry = entry
                                } label: {
                                    EntryCard(entry: entry)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(20)
                }
                .phScreenBackground()
            }
        }
        .task(id: session.currentUser?.id) {
            await model.loadEntries(session: session)
        }
    }

}

struct F8SharePreview: View {

    @Environment(\.dismiss) private var dismiss

    @State private var photoSelections: [PhotosPickerItem] = []
    @State private var photos: [Data] = []
    @State private var loadingPhotos = false
    @State private var publishing = false
    @State private var publishError: String?
    @State private var caption = ""
    @State private var visibility = "Public"
    @State private var showExternalShare = false
    @State private var showSystemShare = false
    @State private var showExporter = false
    @State private var showSaveError = false

    @FocusState private var captionFocused: Bool

    let entry: HobbyEntry
    let onBack: () -> Void
    let onPublish: @MainActor (String, String, [Data]) async throws -> Void

    private var shareText: String {

        let text = caption.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        return [
            entry.title,
            "Completed \(entry.dateText)",
            "PearlHunt",
            text
        ]
        .filter { !$0.isEmpty }
        .joined(separator: "\n")
    }

    var body: some View {

        ScrollView {

            VStack(alignment: .leading, spacing: 16) {

                F8PageHeader(title: "Share") {
                    onBack()
                }

                previewCard

                Text("PHOTOS")
                    .font(.phCaption)
                    .foregroundStyle(Color.phInk2)

                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(photos.indices, id: \.self) { i in
                            if let photo = UIImage(data: photos[i]) {
                                Image(uiImage: photo)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 100, height: 100)
                                    .clipped()
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                    .overlay(alignment: .topTrailing) {
                                        Button {
                                            photos.remove(at: i)
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .foregroundStyle(Color.white, Color.phInk)
                                                .padding(5)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel("Remove photo")
                                        .disabled(loadingPhotos || publishing)
                                    }
                            }
                        }

                        if photos.count < 3 {
                            PhotosPicker(
                                selection: $photoSelections,
                                maxSelectionCount: 3 - photos.count,
                                matching: .images
                            ) {
                                VStack(spacing: 6) {
                                    Image(systemName: "plus")
                                    Text("Add photos").font(.phCaption)
                                }
                                .foregroundStyle(Color.phInk2)
                                .frame(width: 100, height: 100)
                                .background(
                                    Color.phSand,
                                    in: RoundedRectangle(cornerRadius: 12)
                                )
                            }
                            .disabled(loadingPhotos || publishing)
                        }
                    }
                }
                .scrollIndicators(.hidden)

                Text("\(photos.count) / 3 photos")
                    .font(.phCaption)
                    .foregroundStyle(Color.phInk2)

                if loadingPhotos {
                    ProgressView()
                }

                Text("Add a caption")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.phInk2)

                TextEditor(text: $caption)
                    .focused($captionFocused)
                    .font(.system(size: 14))
                    .foregroundStyle(Color.phInk)
                    .scrollContentBackground(.hidden)
                    .padding(8)
                    .frame(
                        height: showExternalShare
                        ? 90
                        : 124
                    )
                    .background(
                        Color.phSurface,
                        in: RoundedRectangle(
                            cornerRadius: 12
                        )
                    )
                    .overlay {

                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(
                                Color.phLine,
                                lineWidth: 1
                            )
                    }
                    .onChange(of: caption) { _, value in

                        if value.count > f8TextLimit {

                            caption = String(
                                value.prefix(f8TextLimit)
                            )
                        }
                    }

                Text(
                    "\(caption.count) / \(f8TextLimit)"
                )
                .font(.system(size: 12))
                .foregroundStyle(Color.phInk2)
                .frame(
                    maxWidth: .infinity,
                    alignment: .trailing
                )

                Text("VISIBLE TO")
                    .font(.system(
                        size: 12,
                        weight: .semibold
                    ))
                    .foregroundStyle(Color.phInk2)
                    .opacity(showExternalShare ? 0 : 1)

                HStack(spacing: 4) {

                    visibilityButton("Public")

                    visibilityButton("Friends only")
                }
                .padding(4)
                .background(
                    Color.phSand,
                    in: RoundedRectangle(
                        cornerRadius: 13
                    )
                )
                .opacity(showExternalShare ? 0 : 1)

                VStack(spacing: 10) {

                    F8ActionButton(
                        title: publishing ? "Publishing..." : "Post to community feed"
                    ) {

                        guard !publishing,
                              !loadingPhotos,
                              photoSelections.isEmpty else { return }

                        publishing = true

                        Task { @MainActor in
                            defer { publishing = false }

                            do {
                                try await onPublish(
                                    caption.trimmingCharacters(
                                        in: .whitespacesAndNewlines
                                    ),
                                    visibility,
                                    photos
                                )

                                dismiss()

                            } catch {
                                publishError = error.localizedDescription
                            }
                        }
                    }
                    .disabled(
                        publishing || loadingPhotos || !photoSelections.isEmpty
                    )

                    F8ActionButton(
                        title: "Share to other apps",
                        primary: false
                    ) {

                        captionFocused = false

                        showExternalShare = true
                    }
                }
                .padding(.top, 16)
                .opacity(showExternalShare ? 0 : 1)
            }
            .padding(20)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .disabled(publishing)
        .interactiveDismissDisabled(publishing)
        .onChange(of: photoSelections) { _, items in

            guard !items.isEmpty,
                  !loadingPhotos else { return }

            loadingPhotos = true

            Task { @MainActor in
                defer {
                    photoSelections = []
                    loadingPhotos = false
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
                            publishError = "Could not load a selected photo."
                            continue
                        }

                        photos.append(bytes)

                    } catch {
                        publishError = error.localizedDescription
                    }
                }
            }
        }
        .alert("Community Feed", isPresented: Binding(
            get: { publishError != nil },
            set: { if !$0 { publishError = nil } }
        )) {
            Button("OK", role: .cancel) {
                publishError = nil
            }
        } message: {
            Text(publishError ?? "")
        }
        .phScreenBackground()
        .onAppear {
            visibility = entry.visibility == .everyone ? "Public" : "Friends only"
        }
        .overlay {

            if showExternalShare {

                ZStack(alignment: .bottom) {

                    Color.black.opacity(0.01)
                        .ignoresSafeArea()
                        .onTapGesture {

                            showExternalShare = false
                        }

                    F8CustomSharePanel(
                        entry: entry,
                        text: shareText,
                        onClose: {

                            showExternalShare = false
                        },
                        onMore: {
                            showExternalShare = false
                            showSystemShare = true
                        },
                        onSave: {
                            showExternalShare = false
                            showExporter = true
                        }
                    )
                    .frame(maxWidth: .infinity)
                    .shadow(
                        color: .black.opacity(0.15),
                        radius: 12
                    )
                    .transition(.move(edge: .bottom))
                }
                .ignoresSafeArea(edges: .bottom)
            }
        }
        .animation(
            .easeInOut(duration: 0.25),
            value: showExternalShare
        )
        .sheet(isPresented: $showSystemShare) {

            F8SystemShareSheet(
                text: shareText,
                onFinish: {
                    showSystemShare = false
                }
            )
            .presentationDetents([.large])
            .presentationBackground(Color.phSurface)
            .presentationDragIndicator(.visible)
        }
        .fileExporter(
            isPresented: $showExporter,
            document: F8ShareTextDocument(text: shareText),
            contentType: .plainText,
            defaultFilename: "PearlHunt"
        ) { result in

            switch result {

            case .success:
                showExternalShare = false

            case .failure:
                showSaveError = true
            }
        }
        .alert(
            "Unable to save file",
            isPresented: $showSaveError
        ) {
            Button("OK", role: .cancel) {}
        }
    }

    // MARK: - Preview Card

    private var previewCard: some View {

        VStack(alignment: .leading, spacing: 0) {

            F8ActivityImage(category: entry.category, photoURL: entry.photoURL, height: 140)

            VStack(alignment: .leading, spacing: 5) {

                Text(entry.title)
                    .font(.system(
                        size: 16,
                        weight: .bold
                    ))
                    .foregroundStyle(Color.phInk)

                Text("Completed \(entry.dateText)")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.phInk2)

                Text("PearlHunt")
                    .font(.system(
                        size: 12,
                        weight: .semibold
                    ))
                    .foregroundStyle(Color.phBrand)
            }
            .frame(
                maxWidth: .infinity,
                alignment: .leading
            )
            .padding(12)
        }
        .background(
            Color.phSurface,
            in: RoundedRectangle(cornerRadius: 14)
        )
        .clipShape(
            RoundedRectangle(cornerRadius: 14)
        )
        .overlay {

            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(
                    Color.phLine,
                    lineWidth: 1
                )
        }
    }

    // MARK: - Visibility Button

    private func visibilityButton(
        _ title: String
    ) -> some View {

        Button {

            visibility = title

        } label: {

            Text(title)
                .font(.system(
                    size: 14,
                    weight: .semibold
                ))
                .foregroundStyle(
                    visibility == title
                    ? Color.phInk
                    : Color.phInk2
                )
                .frame(maxWidth: .infinity)
                .frame(height: 35)
                .background {

                    if visibility == title {

                        RoundedRectangle(cornerRadius: 9)
                            .fill(Color.phSurface)
                    }
                }
        }
        .buttonStyle(.plain)
    }
}
