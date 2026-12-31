import SwiftUI
import PhotosUI

struct NewEntryView: View {
    var onSave: (HobbyEntry) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(SessionStore.self) private var session
    @State private var viewModel: NewEntryViewModel
    @State private var askToDiscard = false

    // a new, empty entry (the + button)
    init(onSave: @escaping (HobbyEntry) -> Void) {
        _viewModel = State(initialValue: NewEntryViewModel())
        self.onSave = onSave
    }

    // changing an entry that already exists
    init(editing entry: HobbyEntry, onSave: @escaping (HobbyEntry) -> Void) {
        _viewModel = State(initialValue: NewEntryViewModel(editing: entry))
        self.onSave = onSave
    }

    // a past booking added to the log
    init(booking: Booking, onSave: @escaping (HobbyEntry) -> Void) {
        _viewModel = State(initialValue: NewEntryViewModel(booking: booking))
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.l) {
                    if let error = viewModel.errorMessage {
                        MessageBanner(text: error)
                    }

                    if let bookingNote = viewModel.bookingNote {
                        MessageBanner(text: bookingNote, style: .info)
                    }

                    photoSection

                    PHTextField("Title", text: $viewModel.title, systemImage: "pencil",
                                prompt: "e.g. Pottery for Beginners", error: viewModel.titleError)

                    HStack {
                        Text("Category").font(.phCallout).foregroundStyle(Color.phInk2)
                        Spacer()
                        Picker("Category", selection: $viewModel.category) {
                            ForEach(HobbyEntry.categories, id: \.self) { Text($0).tag($0) }
                        }
                        .tint(.phInk)
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 52)
                    .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).strokeBorder(Color.phLine))

                    DatePicker("Date", selection: $viewModel.date, in: ...Date.now, displayedComponents: .date)
                        .font(.phCallout)
                        .foregroundStyle(Color.phInk2)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 52)
                        .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).strokeBorder(Color.phLine))

                    notesSection

                    VStack(alignment: .leading, spacing: PHSpacing.xs) {
                        Text("Who can see this").phOverline()
                        Picker("Visibility", selection: $viewModel.visibility) {
                            ForEach(EntryVisibility.allCases, id: \.self) { option in
                                Text(option.label).tag(option)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                }
                .padding(PHSpacing.l)
            }
            .scrollDismissesKeyboard(.interactively)
            .phScreenBackground()
            .navigationTitle(viewModel.isEditing ? "Edit entry" : "New entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        if viewModel.hasUnsavedChanges {
                            askToDiscard = true
                        } else {
                            dismiss()
                        }
                    }
                    .disabled(viewModel.isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if viewModel.isSaving {
                        ProgressView()
                    } else {
                        Button("Save") {
                            Task {
                                if let entry = await viewModel.save(userId: session.currentUser?.id) {
                                    onSave(entry)
                                    dismiss()
                                }
                            }
                        }
                        .fontWeight(.semibold)
                        // wait for the photo, so the entry isn't saved without it
                        .disabled(viewModel.isLoadingPhoto)
                    }
                }
            }
            .onChange(of: viewModel.photoItem) {
                Task { await viewModel.loadPhoto() }
            }
            .onChange(of: viewModel.title) { viewModel.titleError = nil }
            .onChange(of: viewModel.notes) { viewModel.notesError = nil }
            .task { await viewModel.loadDefaultVisibility(userId: session.currentUser?.id) }
            .interactiveDismissDisabled(viewModel.isSaving || viewModel.hasUnsavedChanges)
            .alert("Discard your changes?", isPresented: $askToDiscard) {
                Button("Keep editing", role: .cancel) {}
                Button("Discard", role: .destructive) { dismiss() }
            } message: {
                Text("What you've added here won't be saved.")
            }
        }
    }

    private var photoSection: some View {
        let isLoadingPhoto = viewModel.isLoadingPhoto
        let photoData = viewModel.photoData
        let existingPhotoURL = viewModel.existingPhotoURL
        return VStack(alignment: .leading, spacing: 6) {
            PhotosPicker(selection: $viewModel.photoItem, matching: .images) {
                ZStack {
                    if isLoadingPhoto {
                        ProgressView()
                    } else if let data = photoData, let image = UIImage(data: data) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                    } else if let urlString = existingPhotoURL, let url = URL(string: urlString) {
                        // the photo the entry already has
                        AsyncImage(url: url) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            ProgressView()
                        }
                    } else {
                        VStack(spacing: PHSpacing.xs) {
                            Image(systemName: "camera")
                                .font(.title2)
                            Text("Add a photo (optional)")
                                .font(.phCallout)
                        }
                        .foregroundStyle(Color.phInk2)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 180)
                .background(Color.phSand)
                .clipShape(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
            }
            .buttonStyle(.plain)

            HStack {
                if let photoError = viewModel.photoError {
                    Label(photoError, systemImage: "exclamationmark.circle.fill")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phBrand)
                }
                Spacer()
                if viewModel.photoItem != nil || viewModel.existingPhotoURL != nil {
                    Button("Remove photo") { viewModel.removePhoto() }
                        .font(.phFootnote)
                        .foregroundStyle(Color.phBrand)
                }
            }
        }
    }

    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Notes").font(.phCaption).foregroundStyle(Color.phInk2)
            TextEditor(text: $viewModel.notes)
                .font(.phBody)
                .scrollContentBackground(.hidden)
                .frame(minHeight: 110)
                .padding(10)
                .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous)
                        .strokeBorder(viewModel.notesError == nil ? Color.phLine : Color.phBrand,
                                      lineWidth: viewModel.notesError == nil ? 1 : 2)
                )
            HStack {
                if let notesError = viewModel.notesError {
                    Label(notesError, systemImage: "exclamationmark.circle.fill")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phBrand)
                }
                Spacer()
                Text("\(viewModel.notes.count) / \(HobbyEntry.notesLimit)")
                    .font(.phCaption)
                    .foregroundStyle(viewModel.notes.count > HobbyEntry.notesLimit ? Color.phBrand : Color.phInk3)
            }
        }
    }
}

#Preview {
    NewEntryView { _ in }
        .environment(SessionStore())
}
