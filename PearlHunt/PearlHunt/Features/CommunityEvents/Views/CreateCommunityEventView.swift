import SwiftUI
import PhotosUI

/// F10 · New community event (and Edit & resubmit).
/// Prototype: CreateCommunityEvent / CreateEventErrors / EventSubmitted (Ali Mohsin).
/// Community events are always free and checked by an admin before they appear.
struct CreateCommunityEventView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    /// nil = new event; otherwise the event being edited (it goes back to the admin).
    let editing: CommunityEvent?
    var onSaved: () -> Void = {}

    @State private var draft = CommunityEventDraft()
    @State private var triedToSubmit = false
    @State private var photoItem: PhotosPickerItem?
    @State private var photo: UIImage?
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var submitted = false
    @State private var didPrefill = false

    private let durations = [30, 60, 90, 120, 150, 180, 240, 300, 360]

    var body: some View {
        Group {
            if submitted {
                submittedScreen
            } else {
                form
            }
        }
        .phScreenBackground()
        .navigationTitle(submitted ? "" : (editing == nil ? "New community event" : "Edit event"))
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(submitted)
        .toolbar(.hidden, for: .tabBar)
        .onAppear {
            guard !didPrefill, let editing else { return }
            draft = CommunityEventDraft(event: editing)
            didPrefill = true
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    photo = UIImage(data: data)
                }
            }
        }
    }

    // MARK: Form

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                Text(editing == nil
                     ? "Community events are always free and checked by an admin before they appear."
                     : "Saving sends your event back to the admin to check again.")
                    .font(.phFootnote).foregroundStyle(Color.phInk2)

                if let note = editing?.adminNote, !note.isEmpty {
                    Label("Admin's note: \(note)", systemImage: "text.bubble")
                        .font(.phSubhead).foregroundStyle(Color.phInk)
                        .padding(PHSpacing.s)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.phWarningTint, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                }

                field("Event name", error: draft.titleError) {
                    TextField("e.g. Beach Clean-up · Karbabad", text: $draft.title)
                        .textInputAutocapitalization(.words)
                }

                field("Date & time", error: draft.dateError) {
                    HStack {
                        Image(systemName: "calendar").foregroundStyle(Color.phInk2)
                        DatePicker("Date & time", selection: $draft.eventDate, in: Date.now..., displayedComponents: [.date, .hourAndMinute])
                            .labelsHidden()
                        Spacer()
                    }
                }

                field("How long", error: nil) {
                    Picker("How long", selection: $draft.durationMinutes) {
                        ForEach(durations, id: \.self) { minutes in
                            Text(durationText(minutes)).tag(minutes)
                        }
                    }
                    .pickerStyle(.menu)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                field("Meeting point", error: draft.placeError) {
                    HStack {
                        Image(systemName: "mappin.and.ellipse").foregroundStyle(Color.phInk2)
                        TextField("Add a public meeting point", text: $draft.meetingPoint)
                    }
                }

                HStack(alignment: .top, spacing: PHSpacing.s) {
                    field("Capacity", error: draft.capacityError) {
                        Stepper(value: $draft.capacity, in: 2...500) {
                            Text("\(draft.capacity) people")
                        }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Price").font(.phSubhead.weight(.semibold)).foregroundStyle(Color.phInk)
                        HStack {
                            Text("Free")
                            Spacer()
                            Image(systemName: "lock").foregroundStyle(Color.phInk2)
                        }
                        .padding(PHSpacing.s)
                        .frame(minHeight: 48)
                        .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).stroke(Color.phLine))
                        Text("Always free").font(.phCaption).foregroundStyle(Color.phInk2)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .frame(width: 120)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Price: free. Community events are always free.")
                }

                field("Description", error: draft.detailsError) {
                    TextField("What will people do? What should they bring?", text: $draft.details, axis: .vertical)
                        .lineLimit(3...8)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Photo (optional)").font(.phSubhead.weight(.semibold)).foregroundStyle(Color.phInk)
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        ZStack {
                            RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous)
                                .fill(Color.phSand)
                            if let photo {
                                Image(uiImage: photo).resizable().scaledToFill()
                            } else if let url = editing?.photoURL, !url.isEmpty, let link = URL(string: url) {
                                AsyncImage(url: link) { $0.resizable().scaledToFill() } placeholder: { ProgressView() }
                            } else {
                                Label("Add a photo", systemImage: "photo.badge.plus")
                                    .font(.phSubhead.weight(.semibold)).foregroundStyle(Color.phInk2)
                            }
                        }
                        .frame(height: 140)
                        .clipShape(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
                    }
                    .accessibilityLabel(photo == nil ? "Add a photo" : "Change photo")
                }

                if let errorMessage {
                    Text(errorMessage).font(.phFootnote).foregroundStyle(Color.phBrand)
                }
            }
            .padding(PHSpacing.l)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            PHButton(editing == nil ? "Submit for verification" : "Save & resubmit", isLoading: isSaving) { submit() }
                .disabled(isSaving)
                .padding(.horizontal, PHSpacing.l)
                .padding(.vertical, PHSpacing.s)
                .background(Color.phBackground)
        }
    }

    /// A labelled input; the red message appears only after the first "Submit" tap.
    private func field<Content: View>(_ title: String, error: String?, @ViewBuilder content: () -> Content) -> some View {
        let showsError = triedToSubmit && error != nil
        return VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.phSubhead.weight(.semibold)).foregroundStyle(Color.phInk)
            content()
                .padding(PHSpacing.s)
                .frame(minHeight: 48)
                .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous)
                    .stroke(showsError ? Color.phBrand : Color.phLine, lineWidth: showsError ? 1.5 : 1))
            if showsError, let error {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.phCaption).foregroundStyle(Color.phBrand)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func durationText(_ minutes: Int) -> String {
        let hours = minutes / 60, rest = minutes % 60
        switch (hours, rest) {
        case (0, _): return "\(rest) min"
        case (_, 0): return "\(hours) hour\(hours == 1 ? "" : "s")"
        default: return "\(hours) h \(rest) min"
        }
    }

    private func submit() {
        triedToSubmit = true
        errorMessage = nil
        guard draft.isValid else {
            errorMessage = "Please fix the highlighted fields."
            return
        }
        guard let user = session.currentUser, let uid = user.id else { return }
        isSaving = true
        Task {
            do {
                let service = CommunityEventService()
                if let editing {
                    try await service.update(editing, with: draft, photo: photo)
                } else {
                    try await service.create(draft, photo: photo, hostId: uid, hostName: user.fullName,
                                             community: user.communityName ?? "")
                }
                onSaved()
                withAnimation { submitted = true }
            } catch {
                errorMessage = "Couldn't send your event. \(error.localizedDescription)"
            }
            isSaving = false
        }
    }

    // MARK: Sent

    private var submittedScreen: some View {
        VStack(spacing: PHSpacing.l) {
            Spacer()
            Image(systemName: "clock")
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(Color.phWarning)
                .frame(width: 88, height: 88)
                .background(Color.phWarningTint, in: Circle())
                .accessibilityHidden(true)
            VStack(spacing: PHSpacing.s) {
                Text("Sent for verification").font(.phTitle1).foregroundStyle(Color.phInk)
                Text("An admin will check “\(draft.trimmedTitle)” within 24 hours. You'll get a notification when it's live in the community calendar.")
                    .font(.phBody).foregroundStyle(Color.phInk2)
                    .multilineTextAlignment(.center)
            }
            Spacer()
            PHButton("Back to my events") { dismiss() }
        }
        .padding(PHSpacing.l)
    }
}
