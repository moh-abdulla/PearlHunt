import SwiftUI
import PhotosUI

/// Prototype: EditProfile_Hadi_202402220
/// Name, username, photo, bio and hobby categories — all saved to `users/{uid}`, so other people
/// (and chats) see the same name and photo. The photo is uploaded to Cloudinary.
/// (Change password lives in Account management.)
struct EditProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionStore.self) private var session

    @State private var fullName = ""
    @State private var username = ""
    @State private var usernameTaken = false
    @State private var availability = UsernameAvailability()
    @State private var bio = ""
    @State private var selectedHobbies: Set<String> = []
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var newPhoto: UIImage?
    @State private var isSaving = false
    @State private var savedMessage: String?
    @State private var errorMessage: String?

    private let bioLimit = 150
    private var user: AppUser? { session.currentUser }
    private var trimmedName: String { fullName.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var nameError: String? { trimmedName.isEmpty ? "Please enter your name." : nil }
    private var normalizedUsername: String { UsernameService.normalize(username) }
    private var usernameError: String? {
        if usernameTaken { return "That username is already taken. Try another one." }
        if normalizedUsername.isEmpty {
            // Older accounts may not have one yet — that's fine until they pick one.
            return (user?.username ?? "").isEmpty ? nil : "Please enter a username."
        }
        return UsernameService.isValid(normalizedUsername) ? nil : UsernameService.rule
    }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 16) {
                    avatar
                    VStack(alignment: .leading, spacing: 4) {
                        Text(trimmedName.isEmpty ? "Your name" : trimmedName).font(.headline)
                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            Text(newPhoto == nil && user?.photoURL == nil ? "Add photo" : "Change photo")
                                .font(.subheadline)
                                .foregroundStyle(Color.phBrand)
                                .frame(minHeight: 44)
                        }
                    }
                }
                .padding(.vertical, 4)
            }

            Section {
                TextField("Full name", text: $fullName)
                    .textContentType(.name)
                    .submitLabel(.done)
            } header: {
                Text("Full name")
            } footer: {
                if let nameError { Text(nameError).foregroundStyle(Color.phBrand) }
            }

            Section {
                HStack(spacing: 4) {
                    Text("@").foregroundStyle(.secondary)
                    TextField("username", text: $username)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onChange(of: username) { _, newValue in
                            usernameTaken = false
                            let cleaned = UsernameService.filtered(newValue)
                            if cleaned != newValue { username = cleaned }
                            availability.check(cleaned, current: user?.username, uid: user?.id)
                        }
                }
            } header: {
                Text("Username")
            } footer: {
                if let usernameError {
                    Text(usernameError).foregroundStyle(Color.phBrand)
                } else if availability.state != .idle {
                    UsernameAvailabilityLabel(state: availability.state, name: normalizedUsername)
                } else {
                    Text("You can log in with your username or your email.")
                }
            }

            Section {
                TextField("Tell people about your hobbies…", text: $bio, axis: .vertical)
                    .lineLimit(3...6)
                    .onChange(of: bio) { _, newValue in
                        if newValue.count > bioLimit { bio = String(newValue.prefix(bioLimit)) }
                    }
            } header: {
                Text("Bio")
            } footer: {
                HStack {
                    Spacer()
                    Text("\(bio.count) / \(bioLimit)")
                }
            }

            Section("Hobby categories") {
                HobbyPicker(selected: $selectedHobbies)
                    .padding(.vertical, 4)
            }

            if let errorMessage {
                Section {
                    Text(errorMessage).font(.footnote).foregroundStyle(Color.phBrand)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color("AppBackground").ignoresSafeArea())
        .navigationTitle("Edit profile")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            PHButton("Save changes", isLoading: isSaving) {
                Task { await save() }
            }
            .disabled(nameError != nil || usernameError != nil || availability.state == .taken || isSaving)
            .padding(.horizontal, PHSpacing.l)
            .padding(.vertical, PHSpacing.xs)
            .background(Color("AppBackground"))
        }
        .overlay(alignment: .bottom) {
            if let savedMessage {
                ProfileToast(text: savedMessage)
                    .padding(.bottom, 90)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: savedMessage)
        .onAppear(perform: fillFromProfile)
        .onChange(of: selectedPhotoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    newPhoto = image
                }
            }
        }
    }

    @ViewBuilder
    private var avatar: some View {
        if let newPhoto {
            Image(uiImage: newPhoto)
                .resizable()
                .scaledToFill()
                .frame(width: 70, height: 70)
                .clipShape(Circle())
        } else {
            ChatAvatar(name: trimmedName.isEmpty ? "?" : trimmedName, seed: user?.id ?? "",
                       photoURL: user?.photoURL, size: 70)
        }
    }

    private func fillFromProfile() {
        guard let user, fullName.isEmpty else { return }
        fullName = user.fullName
        username = user.username ?? ""
        bio = user.bio ?? ""
        selectedHobbies = Set(user.hobbies ?? [])
    }

    private func save() async {
        guard let uid = user?.id, let email = user?.email, nameError == nil, usernameError == nil else { return }
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }
        do {
            // New or changed username: reserve it first (stops if someone else has it).
            let oldUsername = user?.username ?? ""
            if !normalizedUsername.isEmpty && normalizedUsername != oldUsername {
                do {
                    try await UsernameService().claim(normalizedUsername, uid: uid, email: email,
                                                      replacing: oldUsername)
                } catch UsernameError.taken {
                    usernameTaken = true
                    availability.markTaken(normalizedUsername)
                    return
                }
            }
            var photoURL: String?
            if let newPhoto {
                photoURL = try await ProfilePhotoUploader.uploadProfilePhoto(newPhoto)
            }
            try await UserService().updateProfile(uid: uid, fullName: trimmedName, bio: bio,
                                                  hobbies: HobbyCategories.all.filter(selectedHobbies.contains),
                                                  photoURL: photoURL)
            await session.refreshUser()
            savedMessage = "Profile updated"
            try? await Task.sleep(for: .seconds(1))
            dismiss()
        } catch {
            errorMessage = "Couldn't save your profile. \(error.localizedDescription)"
        }
    }
}

/// Hobby chips that wrap onto new lines (Edit profile + Profile setup).
struct HobbyPicker: View {
    @Binding var selected: Set<String>

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(HobbyCategories.all, id: \.self) { hobby in
                let isOn = selected.contains(hobby)
                Button {
                    if isOn { selected.remove(hobby) } else { selected.insert(hobby) }
                } label: {
                    HobbyTag(title: hobby, isSelected: isOn)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }
}

struct HobbyTag: View {
    let title: String
    let isSelected: Bool

    var body: some View {
        Text(title)
            .font(.subheadline)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(isSelected ? Color.phInk : Color.phSurface, in: Capsule())
            .foregroundStyle(isSelected ? Color.phBackground : Color.phInk)
            .overlay(Capsule().strokeBorder(Color.phLine, lineWidth: isSelected ? 0 : 1))
    }
}

/// Dark confirmation message at the bottom, e.g. "Profile updated" (F5 screens).
struct ProfileToast: View {
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle")
            Text(text).font(.footnote)
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color.black.opacity(0.85), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, 16)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}
