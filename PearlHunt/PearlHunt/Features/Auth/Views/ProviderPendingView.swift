import SwiftUI
import PhotosUI
import FirebaseAuth
import FirebaseFirestore

/// Prototype: ProviderPendingApproval_Hadi_202402220
/// Shown to providers until an admin approves their business (F9 · Ali Mohsin sets
/// `users/{uid}.providerStatus` to "approved" or "rejected" with an `adminNote`).
/// Meanwhile they can browse as an Explorer or edit their application.
struct ProviderPendingView: View {
    @Environment(SessionStore.self) private var session
    @State private var isBrowsing = false
    @State private var showEdit = false
    @State private var showLogOut = false
    @State private var listener: ListenerRegistration?

    private var user: AppUser? { session.currentUser }
    private var isRejected: Bool { user?.providerStatus == .rejected }

    var body: some View {
        if isBrowsing {
            // "Browse as explorer": the Explorer tabs, with a way back to the application.
            ExplorerTabs()
                .overlay(alignment: .top) {
                    Button {
                        isBrowsing = false
                    } label: {
                        Label("Provider application · \(isRejected ? "needs changes" : "under review")",
                              systemImage: "chevron.left")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.black.opacity(0.8), in: Capsule())
                    }
                    .padding(.top, 4)
                }
        } else {
            NavigationStack {
                content
                    .navigationDestination(isPresented: $showEdit) { ProviderApplicationView() }
            }
            .task(id: user?.id) { watchForApproval() }
            .onDisappear { listener?.remove(); listener = nil }
        }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                Image(systemName: isRejected ? "exclamationmark.triangle" : "clock")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(isRejected ? Color.phBrand : Color.phWarning)
                    .frame(width: 60, height: 60)
                    .background(isRejected ? Color.phBrandTint : Color.phWarningTint, in: Circle())

                Text(isRejected ? "Your application needs changes" : "Your provider account is under review")
                    .font(.phTitle1)
                    .foregroundStyle(Color.phInk)
                Text(isRejected
                     ? "An admin couldn't approve your business yet. Check the note below, update your details and send it again."
                     : "An admin checks every provider and community host before they can publish. This usually takes 1–2 business days.")
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)

                VStack(spacing: 0) {
                    step("Email verified", detail: user?.email, done: true)
                    Divider().padding(.leading, 48)
                    step("Business details submitted",
                         detail: user?.crNumber.map { "CR no. \($0)" } ?? "Not sent yet",
                         done: user?.crNumber != nil)
                    Divider().padding(.leading, 48)
                    step("Admin approval",
                         detail: approvalDetail,
                         done: false, waiting: !isRejected, failed: isRejected)
                }
                .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).strokeBorder(Color.phLine))

                if let note = user?.adminNote, isRejected {
                    MessageBanner(text: "Admin: \(note)", style: .error)
                }

                Label("Meanwhile you can browse PearlHunt as an explorer. We'll let you know in the app and by email when you're approved.",
                      systemImage: "bell")
                    .font(.phFootnote)
                    .foregroundStyle(Color.phInk2)
                    .padding(PHSpacing.s)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.phSand, in: RoundedRectangle(cornerRadius: PHRadius.s, style: .continuous))
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .refreshable { await session.refreshUser() }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: PHSpacing.xs) {
                PHButton("Browse as explorer") { isBrowsing = true }
                PHButton(isRejected ? "Update application" : "Edit application", kind: .secondary) { showEdit = true }
                // Here rather than at the end of the page, so it's always visible without scrolling.
                Button("Log out") { showLogOut = true }
                    .font(.phCallout)
                    .foregroundStyle(Color.phInk2)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .padding(.horizontal, PHSpacing.l)
            .padding(.vertical, PHSpacing.xs)
            .background(Color.phBackground)
        }
        .alert("Log out of PearlHunt?", isPresented: $showLogOut) {
            Button("Cancel", role: .cancel) {}
            Button("Log out", role: .destructive) { session.signOut() }
        }
    }

    private var approvalDetail: String {
        if isRejected { return "Changes requested" }
        if let date = user?.applicationSubmittedAt {
            return "Pending · submitted \(date.formatted(date: .abbreviated, time: .shortened))"
        }
        return "Pending"
    }

    private func step(_ title: String, detail: String?, done: Bool, waiting: Bool = false, failed: Bool = false) -> some View {
        HStack(spacing: 12) {
            Image(systemName: failed ? "xmark.circle.fill" : done ? "checkmark.circle.fill" : "clock")
                .font(.system(size: 20))
                .foregroundStyle(failed ? Color.phBrand : done ? Color.phSuccess : Color.phWarning)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.phCallout).foregroundStyle(Color.phInk)
                if let detail { Text(detail).font(.phCaption).foregroundStyle(Color.phInk3) }
            }
            Spacer()
        }
        .padding(PHSpacing.s)
        .accessibilityElement(children: .combine)
    }

    /// When an admin approves or rejects, reload the profile so the app moves on by itself.
    private func watchForApproval() {
        guard listener == nil, let uid = user?.id else { return }
        let current = user?.providerStatus
        listener = Firestore.firestore().collection("users").document(uid).addSnapshotListener { snapshot, _ in
            let status = (snapshot?.data()?["providerStatus"] as? String).flatMap(ProviderStatus.init(rawValue:))
            if status != current {
                Task { @MainActor in await session.refreshUser() }
            }
        }
    }
}

/// Edit / resend the provider application (business name, CR number, document).
struct ProviderApplicationView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    @State private var businessName = ""
    @State private var crNumber = ""
    @State private var documentItem: PhotosPickerItem?
    @State private var newDocument: UIImage?
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var didFill = false

    private var crValid: Bool { crNumber.filter(\.isNumber).count >= 5 }
    private var canSave: Bool {
        !businessName.trimmingCharacters(in: .whitespaces).isEmpty && crValid
            && (newDocument != nil || session.currentUser?.documentURL != nil)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                PHTextField("Business name", text: $businessName, systemImage: "storefront",
                            prompt: "e.g. Clay Studio Bahrain", contentType: .organizationName)
                PHTextField("Commercial registration (CR) number", text: $crNumber, systemImage: "number",
                            prompt: "e.g. 12345-1", keyboard: .numbersAndPunctuation,
                            error: !crNumber.isEmpty && !crValid ? "Enter your CR number (at least 5 digits)." : nil)
                ProviderDocumentPicker(item: $documentItem, image: newDocument,
                                       existingURL: session.currentUser?.documentURL)
                if let errorMessage {
                    MessageBanner(text: errorMessage, style: .error)
                }
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .safeAreaInset(edge: .bottom) {
            PHButton("Send for review", isLoading: isSaving) { Task { await save() } }
                .disabled(!canSave || isSaving)
                .padding(.horizontal, PHSpacing.l)
                .padding(.vertical, PHSpacing.xs)
        }
        .navigationTitle("Edit application")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !didFill, let user = session.currentUser else { return }
            businessName = user.businessName ?? ""
            crNumber = user.crNumber ?? ""
            didFill = true
        }
        .onChange(of: documentItem) { _, item in
            Task {
                if let item, let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    newDocument = image
                }
            }
        }
    }

    private func save() async {
        guard let uid = session.currentUser?.id else { return }
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }
        do {
            var documentURL: String?
            if let newDocument {
                documentURL = try await ProfilePhotoUploader.uploadDocument(newDocument)
            }
            try await UserService().submitProviderApplication(
                uid: uid,
                businessName: businessName.trimmingCharacters(in: .whitespaces),
                crNumber: crNumber.trimmingCharacters(in: .whitespaces),
                documentURL: documentURL)
            await session.refreshUser()
            dismiss()
        } catch {
            errorMessage = "Couldn't send your application. \(error.localizedDescription)"
        }
    }
}
