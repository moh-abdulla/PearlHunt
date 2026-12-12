import SwiftUI
import PhotosUI

struct NewEntryView: View {
    var onSave: (HobbyEntry) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(SessionStore.self) private var session
    @State private var viewModel = NewEntryViewModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.l) {
                    if let error = viewModel.errorMessage {
                        MessageBanner(text: error)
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
            .navigationTitle("New entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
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
                    }
                }
            }
            .onChange(of: viewModel.photoItem) {
                Task { await viewModel.loadPhoto() }
            }
            .interactiveDismissDisabled(viewModel.isSaving)
        }
    }

    private var photoSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            PhotosPicker(selection: $viewModel.photoItem, matching: .images) {
                ZStack {
                    if let data = viewModel.photoData, let image = UIImage(data: data) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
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
                if viewModel.photoData != nil {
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
