import SwiftUI
import UIKit
import UniformTypeIdentifiers
import PhotosUI

// MARK: - Community Host Highlight

struct F8HighlightView: View {

    @Environment(\.dismiss) private var dismiss
    // F10 (Hadi): the host picks one of their own verified events instead of typing a name.
    @Environment(SessionStore.self) private var session
    @State private var hostEvents: [CommunityEvent] = []
    @State private var eventsLoaded = false

    let onPublish: @MainActor @Sendable (String, String, [Data]) async throws -> Void

    @State private var model = F8HighlightViewModel()

    var body: some View {

        VStack(spacing: 12) {

            ScrollView {

                VStack(alignment: .leading, spacing: 16) {

                    HStack {

                        F8PageHeader(
                            title: "New highlight"
                        ) {
                            if !model.publishing {
                                dismiss()
                            }
                        }

                        Text("Host")
                            .font(.system(
                                size: 12,
                                weight: .semibold
                            ))
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                Color.phInk,
                                in: RoundedRectangle(
                                    cornerRadius: 7
                                )
                            )
                    }

                    Text("Event")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.phInk2)

                    eventPicker

                    Text("PHOTOS")
                        .font(.phCaption)
                        .foregroundStyle(Color.phInk2)

                    ScrollView(.horizontal) {
                        HStack(spacing: 10) {

                            ForEach(model.photos.indices, id: \.self) { i in
                                if let photo = UIImage(data: model.photos[i]) {

                                    Image(uiImage: photo)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 100, height: 100)
                                        .clipped()
                                        .clipShape(
                                            RoundedRectangle(cornerRadius: 12)
                                        )
                                        .overlay(alignment: .topTrailing) {

                                            Button {
                                                model.photos.remove(at: i)
                                            } label: {
                                                Image(systemName: "xmark.circle.fill")
                                                    .foregroundStyle(
                                                        Color.white,
                                                        Color.phInk
                                                    )
                                                    .padding(5)
                                            }
                                            .buttonStyle(.plain)
                                            .accessibilityLabel("Remove photo")
                                            .disabled(
                                                model.loading || model.publishing
                                            )
                                        }
                                }
                            }

                            if model.photos.count < 3 {

                                PhotosPicker(
                                    selection: $model.selections,
                                    maxSelectionCount: 3 - model.photos.count,
                                    matching: .images
                                ) {
                                    VStack(spacing: 6) {

                                        Image(systemName: "plus")

                                        Text("Add photos")
                                            .font(.phCaption)
                                    }
                                    .foregroundStyle(Color.phInk2)
                                    .frame(width: 100, height: 100)
                                    .background(
                                        Color.phSand,
                                        in: RoundedRectangle(cornerRadius: 12)
                                    )
                                }
                                .buttonStyle(.plain)
                                .disabled(
                                    model.loading || model.publishing
                                )
                            }
                        }
                    }
                    .scrollIndicators(.hidden)

                    Text("\(model.photos.count) / 3 photos")
                        .font(.phCaption)
                        .foregroundStyle(Color.phInk2)

                    if model.loading {
                        ProgressView()
                    }

                    if model.photoError {
                        Text("Some photos could not be loaded.")
                            .font(.phCaption)
                            .foregroundStyle(Color.phBrand)
                    }

                    Text("Caption")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.phInk2)

                    TextEditor(text: $model.caption)
                        .font(.system(size: 15))
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .frame(height: 140)
                        .background(
                            Color.phSurface,
                            in: RoundedRectangle(
                                cornerRadius: 12
                            )
                        )
                        .overlay {

                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(
                                    model.caption.count > f8HighlightLimit
                                    ? Color.phBrand
                                    : Color.phLine
                                )
                        }

                    Text(
                        "\(model.caption.count) / \(f8HighlightLimit)"
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(
                        model.caption.count > f8HighlightLimit
                        ? Color.phBrand
                        : Color.phInk2
                    )
                    .frame(
                        maxWidth: .infinity,
                        alignment: .trailing
                    )

                    Label(
                        "Highlights appear in Community feed with an Event highlight tag.",
                        systemImage: "info.circle"
                    )
                    .font(.system(size: 13))
                    .foregroundStyle(Color.phInk2)
                    .padding(12)
                    .background(
                        Color.phSand,
                        in: RoundedRectangle(
                            cornerRadius: 12
                        )
                    )
                }
                .padding(20)
            }
            .scrollIndicators(.hidden)
            .disabled(model.publishing)

            F8ActionButton(
                title: model.publishing ? "Publishing..." : "Publish highlight"
            ) {

                model.publish(onPublish: { [onPublish] event, caption, photos in
                    try await onPublish(event, caption, photos)
                }) {
                    dismiss()
                }
            }
            .disabled(!model.valid)
            .opacity(model.valid ? 1 : 0.5)
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .phScreenBackground()
        .interactiveDismissDisabled(model.publishing)
        .alert(
            "Could not publish",
            isPresented: Binding(
                get: { model.publishError != nil },
                set: { if !$0 { model.publishError = nil } }
            )
        ) {

            Button("OK", role: .cancel) {
                model.publishError = nil
            }

        } message: {

            Text(model.publishError ?? "")
        }
        .onChange(of: model.selections) { _, items in

            model.loadPhotos(items)
        }
    }
}


// MARK: - Event picker (F10 · Hadi)

extension F8HighlightView {
    /// The host's verified events, newest first. Highlights are for events that really happened
    /// or are happening, so pending and rejected events aren't listed.
    @ViewBuilder
    var eventPicker: some View {
        let verified = hostEvents
            .filter { $0.status == .verified }
            .sorted { $0.eventDate > $1.eventDate }
        Menu {
            ForEach(verified) { event in
                Button {
                    model.event = event.title
                } label: {
                    if model.event == event.title {
                        Label(event.title, systemImage: "checkmark")
                    } else {
                        Text("\(event.title) · \(event.eventDate.formatted(.dateTime.day().month(.abbreviated)))")
                    }
                }
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "calendar")
                    .foregroundStyle(Color.phInk2)
                Text(model.event.isEmpty ? (verified.isEmpty ? "No events yet" : "Choose one of your events") : model.event)
                    .font(.system(size: 15))
                    .foregroundStyle(model.event.isEmpty ? Color.phInk3 : Color.phInk)
                    .lineLimit(1)
                Spacer()
                if !eventsLoaded {
                    ProgressView()
                } else {
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.phInk2)
                }
            }
            .padding(12)
            .frame(minHeight: 48)
            .background(Color.phSurface, in: RoundedRectangle(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Color.phLine) }
            .contentShape(Rectangle())
        }
        .disabled(verified.isEmpty || model.publishing)
        .accessibilityLabel("Event")
        .accessibilityValue(model.event.isEmpty ? "None chosen" : model.event)
        .task {
            guard !eventsLoaded, let uid = session.currentUser?.id else { return }
            hostEvents = (try? await CommunityEventService().myEvents(hostId: uid)) ?? []
            eventsLoaded = true
            // Pick the latest event straight away when there's only one choice.
            let choices = hostEvents.filter { $0.status == .verified }
            if model.event.isEmpty, choices.count == 1 { model.event = choices[0].title }
        }

        if eventsLoaded && verified.isEmpty {
            Text("Highlights are for your verified events. Create one in the Events tab first.")
                .font(.phCaption)
                .foregroundStyle(Color.phInk2)
        }
    }
}
