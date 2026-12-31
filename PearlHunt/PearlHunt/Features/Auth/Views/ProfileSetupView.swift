import SwiftUI
import PhotosUI
import FirebaseAuth

/// Prototype: ProfileSetup_Hadi_202402220
/// Photo, bio and hobbies. Providers also send their business details and a document
/// (CR certificate or licence) so an admin can check they're a real business.
/// "Finish setup" uploads the pictures first, then creates the account with everything in one go.
struct ProfileSetupView: View {
    @Binding var path: [AuthRoute]
    @Bindable var draft: SignUpDraft
    @Environment(SessionStore.self) private var session

    @State private var photoItem: PhotosPickerItem?
    @State private var documentItem: PhotosPickerItem?
    @State private var triedToFinish = false
    @State private var isCreating = false
    @State private var status: String?
    @State private var errorMessage: String?

    private let bioLimit = 150
    private var isProvider: Bool { draft.role == .provider }

    private var businessNameError: String? {
        triedToFinish && draft.businessName.trimmingCharacters(in: .whitespaces).isEmpty ? "Enter your business name." : nil
    }
    private var crError: String? {
        guard triedToFinish || !draft.crNumber.isEmpty else { return nil }
        let digits = draft.crNumber.filter(\.isNumber)
        return digits.count >= 5 ? nil : "Enter your CR number (at least 5 digits)."
    }
    private var documentError: Bool { triedToFinish && draft.document == nil }
    private var providerDetailsValid: Bool {
        !draft.businessName.trimmingCharacters(in: .whitespaces).isEmpty
            && draft.crNumber.filter(\.isNumber).count >= 5 && draft.document != nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                // Photo
                let photo = draft.photo
                PhotosPicker(selection: $photoItem, matching: .images) {
                    VStack(spacing: PHSpacing.xs) {
                        Group {
                            if let photo {
                                Image(uiImage: photo).resizable().scaledToFill()
                            } else {
                                Image(systemName: "camera")
                                    .font(.system(size: 26, weight: .medium))
                                    .foregroundStyle(Color.phInk2)
                            }
                        }
                        .frame(width: 88, height: 88)
                        .background(Color.phSand, in: Circle())
                        .clipShape(Circle())
                        Text(photo == nil ? "Add photo" : "Change photo")
                            .font(.phCallout)
                            .foregroundStyle(Color.phBrand)
                    }
                    .frame(maxWidth: .infinity)
                }
                .accessibilityLabel(draft.photo == nil ? "Add profile photo" : "Change profile photo")

                // Bio
                VStack(alignment: .leading, spacing: 6) {
                    Text(isProvider || draft.role == .host ? "About you or your business" : "Bio")
                        .font(.phCaption).foregroundStyle(Color.phInk2)
                    TextField(isProvider || draft.role == .host ? "What do you offer or organise?" : "Tell people about your hobbies…",
                              text: $draft.bio, axis: .vertical)
                        .lineLimit(3...5)
                        .padding(12)
                        .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).strokeBorder(Color.phLine))
                        .onChange(of: draft.bio) { _, value in
                            if value.count > bioLimit { draft.bio = String(value.prefix(bioLimit)) }
                        }
                    Text("\(draft.bio.count) / \(bioLimit)")
                        .font(.phCaption).foregroundStyle(Color.phInk3)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }

                // Hobbies
                Text("Preferred hobby categories").phOverline()
                HobbyPicker(selected: $draft.hobbies)

                if isProvider {
                    providerSection
                } else if draft.role == .host {
                    Label("Community Hosts can add a short description of their community in the bio above.",
                          systemImage: "info.circle")
                        .font(.phFootnote).foregroundStyle(Color.phInk3)
                }

                if let status {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text(status).font(.phFootnote).foregroundStyle(Color.phInk2)
                    }
                }
                if let errorMessage {
                    MessageBanner(text: errorMessage, style: .error)
                }
            }
            .padding(PHSpacing.l)
        }
        .scrollDismissesKeyboard(.interactively)
        .phScreenBackground()
        .safeAreaInset(edge: .bottom) {
            PHButton("Finish setup", isLoading: isCreating) { Task { await finish() } }
                .disabled(isCreating)
                .padding(.horizontal, PHSpacing.l)
                .padding(.vertical, PHSpacing.xs)
                .background(Color.phBackground)
        }
        .navigationTitle("Set up your profile")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(isCreating)
        .onChange(of: photoItem) { _, item in
            Task { if let image = await load(item) { draft.photo = image } }
        }
        .onChange(of: documentItem) { _, item in
            Task { if let image = await load(item) { draft.document = image } }
        }
    }

    private var providerSection: some View {
        VStack(alignment: .leading, spacing: PHSpacing.m) {
            Text("Business details").phOverline()
                .padding(.top, PHSpacing.xs)
            Text("An admin checks every provider before they can publish, so Explorers know they're booking with a real business.")
                .font(.phFootnote).foregroundStyle(Color.phInk2)

            PHTextField("Business name", text: $draft.businessName, systemImage: "storefront",
                        prompt: "e.g. Clay Studio Bahrain", contentType: .organizationName, error: businessNameError)
            PHTextField("Commercial registration (CR) number", text: $draft.crNumber, systemImage: "number",
                        prompt: "e.g. 12345-1", keyboard: .numbersAndPunctuation, error: crError)

            ProviderDocumentPicker(item: $documentItem, image: draft.document, hasError: documentError)
        }
    }

    private func load(_ item: PhotosPickerItem?) async -> UIImage? {
        guard let item, let data = try? await item.loadTransferable(type: Data.self) else { return nil }
        return UIImage(data: data)
    }

    private func finish() async {
        triedToFinish = true
        errorMessage = nil
        if isProvider && !providerDetailsValid {
            errorMessage = "Please add your business details and a document before finishing."
            return
        }
        isCreating = true
        defer { isCreating = false; status = nil }

        do {
            // 1. Upload pictures first (Cloudinary doesn't need an account), so the profile is saved in one go.
            var photoURL: String?
            if let photo = draft.photo {
                status = "Uploading your photo…"
                photoURL = try await ProfilePhotoUploader.uploadProfilePhoto(photo)
            }
            var documentURL: String?
            if isProvider, let document = draft.document {
                status = "Uploading your document…"
                documentURL = try await ProfilePhotoUploader.uploadDocument(document)
            }

            // 2. Create the account + profile.
            status = "Creating your account…"
            var profile = AppUser(id: nil, fullName: draft.trimmedName, email: draft.trimmedEmail, role: draft.role,
                                  bio: draft.bio.isEmpty ? nil : draft.bio, photoURL: photoURL, createdAt: .now)
            profile.username = draft.normalizedUsername.isEmpty ? nil : draft.normalizedUsername
            profile.hobbies = HobbyCategories.all.filter(draft.hobbies.contains)
            profile.acceptedTermsAt = .now
            if isProvider {
                profile.providerStatus = .pending
                profile.businessName = draft.businessName.trimmingCharacters(in: .whitespaces)
                profile.crNumber = draft.crNumber.trimmingCharacters(in: .whitespaces)
                profile.documentURL = documentURL
                profile.applicationSubmittedAt = .now
            }
            if let appleUser = Auth.auth().currentUser {
                // Continue with Apple: the account already exists, so only the profile is saved.
                // (Apple has already checked the email, so there's no verification step.)
                try await UserService().createUser(profile, uid: appleUser.uid)
            } else {
                try await AuthService().signUp(profile: profile, password: draft.password)
            }

            // 3. Load it. AppRouter then shows "Verify your email" (and, for providers, the review screen).
            await session.refreshUser()
        } catch UsernameError.taken {
            // Someone took the username during sign-up: go back to that step to pick another.
            draft.usernameTakenError = "That username was just taken. Try another one."
            path = [.signUp]
        } catch {
            let code = AuthErrorCode(rawValue: (error as NSError).code)
            if code == .emailAlreadyInUse {
                draft.emailTakenError = "This email already has an account."
                path = [.signUp]
            } else {
                errorMessage = error.friendlyMessage
            }
        }
    }
}

/// Upload box for the provider's CR certificate / licence photo (sign-up and Edit application).
struct ProviderDocumentPicker: View {
    @Binding var item: PhotosPickerItem?
    let image: UIImage?
    var existingURL: String? = nil
    var hasError = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Proof of business").font(.phCaption).foregroundStyle(Color.phInk2)
            PhotosPicker(selection: $item, matching: .images) {
                HStack(spacing: 12) {
                    Group {
                        if let image {
                            Image(uiImage: image).resizable().scaledToFill()
                        } else if let existingURL {
                            ChatRemoteImage(urlString: existingURL)
                        } else {
                            Image(systemName: "doc.viewfinder")
                                .font(.system(size: 20, weight: .medium))
                                .foregroundStyle(Color.phInk2)
                        }
                    }
                    .frame(width: 56, height: 56)
                    .background(Color.phSand)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(image == nil && existingURL == nil ? "Upload CR certificate or licence" : "Change document")
                            .font(.phCallout).foregroundStyle(Color.phInk)
                        Text("A clear photo of the document. Only admins can see it.")
                            .font(.phCaption).foregroundStyle(Color.phInk3)
                    }
                    Spacer()
                    Image(systemName: image == nil && existingURL == nil ? "arrow.up.circle" : "checkmark.circle.fill")
                        .foregroundStyle(image == nil && existingURL == nil ? Color.phInk3 : Color.phSuccess)
                }
                .padding(12)
                .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous)
                    .strokeBorder(hasError ? Color.phBrand : Color.phLine, lineWidth: hasError ? 1.5 : 1))
            }
            .buttonStyle(.plain)
            if hasError {
                Text("Please upload a document.").font(.phCaption).foregroundStyle(Color.phBrand)
            }
        }
    }
}
