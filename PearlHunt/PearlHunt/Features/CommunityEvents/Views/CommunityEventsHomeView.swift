import SwiftUI
import PhotosUI
import FirebaseFirestore

/// F10 · Community Events & Badges — Ali Mohsin
struct CommunityEventsHomeView: View {
    @Environment(SessionStore.self) private var session

    @State private var title = ""
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var selectedImage: UIImage?
    @State private var isSubmitting = false
    @State private var statusMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Event Details") {
                    TextField("Event Title", text: $title)
                }

                Section("Proof Image") {
                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        Label(
                            selectedImage == nil ? "Select Proof Image" : "Change Proof Image",
                            systemImage: "photo.on.rectangle"
                        )
                    }

                    if let selectedImage {
                        Image(uiImage: selectedImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 180)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }

                Section {
                    Button {
                        Task { await submitEvent() }
                    } label: {
                        if isSubmitting {
                            HStack(spacing: 8) {
                                ProgressView()
                                Text("Uploading & Submitting...")
                            }
                        } else {
                            Text("Submit Event for Verification")
                        }
                    }
                    .disabled(isSubmitting || title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                if let statusMessage {
                    Section("Status") {
                        Text(statusMessage)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Community Events")
            .onChange(of: selectedPhotoItem) { _, newItem in
                Task {
                    await loadSelectedImage(from: newItem)
                }
            }
        }
    }

    private func loadSelectedImage(from item: PhotosPickerItem?) async {
        guard let item else { return }
        do {
            if let data = try await item.loadTransferable(type: Data.self),
               let uiImage = UIImage(data: data) {
                selectedImage = uiImage
            }
        } catch {
            statusMessage = "Failed to load image: \(error.localizedDescription)"
        }
    }

    private func submitEvent() async {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return }

        isSubmitting = true
        defer { isSubmitting = false }

        let organizerId = session.currentUser?.id ?? "unknown-host"

        do {
            var proofURL = ""
            if let selectedImage {
                proofURL = try await uploadEventProof(image: selectedImage)
            }

            let db = Firestore.firestore()
            let docRef = db.collection(FirestoreCollections.events).document()
            try await docRef.setData([
                "id": docRef.documentID,
                "title": trimmedTitle,
                "organizerId": organizerId,
                "verificationStatus": "pending",
                "proofImageURL": proofURL,
                "createdAt": FieldValue.serverTimestamp()
            ])

            title = ""
            selectedPhotoItem = nil
            selectedImage = nil
            statusMessage = "Event submitted with status 'pending'."
        } catch {
            statusMessage = "Submission failed: \(error.localizedDescription)"
        }
    }
}

#Preview {
    CommunityEventsHomeView()
        .environment(SessionStore())
}
