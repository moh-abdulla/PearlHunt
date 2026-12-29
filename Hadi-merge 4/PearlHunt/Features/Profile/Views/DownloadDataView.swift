import SwiftUI

/// Prototype: DownloadData_Hadi_202402220 → DataRequested_Hadi_202402220
/// Pick what to include and a format; the request is saved in `dataRequests`
/// and the file is emailed as a secure link (the link works for 7 days).
struct DownloadDataView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    private let sections = ["Profile & settings", "Bookings & payments", "Hobby log & badges", "Reviews & posts", "Messages"]
    @State private var selected: Set<String> = ["Profile & settings", "Bookings & payments", "Hobby log & badges", "Reviews & posts"]
    @State private var format = "PDF"
    @State private var isSending = false
    @State private var errorMessage: String?
    @State private var isDone = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                Text("Get a copy of everything PearlHunt stores about you.")
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)

                VStack(spacing: 0) {
                    ForEach(Array(sections.enumerated()), id: \.element) { index, section in
                        if index > 0 { Divider().padding(.leading, PHSpacing.m) }
                        PHCheckbox(isOn: Binding(
                            get: { selected.contains(section) },
                            set: { isOn in if isOn { selected.insert(section) } else { selected.remove(section) } }
                        )) {
                            Text(section).font(.phBody).foregroundStyle(Color.phInk)
                        }
                        .padding(.horizontal, PHSpacing.m)
                        .frame(minHeight: 48)
                    }
                }
                .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).strokeBorder(Color.phLine))

                Text("Format").phOverline()
                Picker("Format", selection: $format) {
                    Text("PDF").tag("PDF")
                    Text("JSON").tag("JSON")
                }
                .pickerStyle(.segmented)

                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "envelope")
                    Text("We'll email a secure download link within 24 hours. The link works for 7 days.")
                }
                .font(.phFootnote)
                .foregroundStyle(Color.phInk2)
                .padding(PHSpacing.s)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.phSand, in: RoundedRectangle(cornerRadius: PHRadius.s, style: .continuous))

                if let errorMessage {
                    MessageBanner(text: errorMessage, style: .error)
                }
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .safeAreaInset(edge: .bottom) {
            PHButton("Request download", isLoading: isSending) {
                Task { await request() }
            }
            .disabled(selected.isEmpty || isSending)
            .padding(.horizontal, PHSpacing.l)
            .padding(.vertical, PHSpacing.xs)
        }
        .navigationTitle("Download my data")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $isDone) {
            // "Done" goes all the way back to Account management.
            DataRequestedView(email: session.currentUser?.email ?? "your email") { dismiss() }
        }
    }

    private func request() async {
        guard let user = session.currentUser, let uid = user.id else { return }
        isSending = true
        errorMessage = nil
        defer { isSending = false }
        do {
            try await UserService().requestDataDownload(uid: uid, email: user.email,
                                                        sections: sections.filter(selected.contains),
                                                        format: format)
            isDone = true
        } catch {
            errorMessage = "Couldn't send your request. Check your connection and try again."
        }
    }
}

/// Prototype: DataRequested_Hadi_202402220
struct DataRequestedView: View {
    let email: String
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: PHSpacing.s) {
            Spacer()
            Image(systemName: "checkmark")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(Color.phSuccess)
                .frame(width: 72, height: 72)
                .background(Color.phSuccessTint, in: Circle())
            Text("Request received")
                .font(.phTitle1)
                .foregroundStyle(Color.phInk)
            Text("We're preparing your file. You'll get an email at \(email) within 24 hours.")
                .font(.phSubhead)
                .foregroundStyle(Color.phInk2)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .padding(PHSpacing.l)
        .frame(maxWidth: .infinity)
        .phScreenBackground()
        .safeAreaInset(edge: .bottom) {
            PHButton("Done") { onDone() }
                .padding(.horizontal, PHSpacing.l)
                .padding(.vertical, PHSpacing.xs)
        }
        .navigationTitle("Download my data")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
    }
}
