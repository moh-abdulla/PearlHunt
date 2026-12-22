import SwiftUI

/// Opened from "View activity" on a shared card or the provider chat's top card.
/// Shows the activity's key details and lets an Explorer message the provider.
///
/// After merging with main, F1's ActivityDetailView can replace this sheet.
struct ChatActivitySummaryView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    let activity: ChatActivity
    /// Called with the provider chat when the user taps "Message provider".
    var onOpenChat: ((Conversation) -> Void)? = nil

    @State private var isOpening = false
    @State private var errorMessage: String?

    private let service = ChatService()

    private var myId: String { session.currentUser?.id ?? "" }
    private var canMessageProvider: Bool {
        onOpenChat != nil && !myId.isEmpty && myId != activity.providerId
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ChatActivityImage(activity: activity)
                        .frame(height: 180)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    VStack(alignment: .leading, spacing: 6) {
                        Text(activity.title)
                            .font(.title3.weight(.bold))
                        Text("by \(activity.providerName)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    ChatCard {
                        detailRow(icon: "mappin.and.ellipse", title: "Place", value: activity.locationName)
                        Divider().padding(.leading, 44)
                        detailRow(icon: "banknote", title: "Price", value: activity.priceText + " per person")
                        if let rating = activity.rating, rating > 0 {
                            Divider().padding(.leading, 44)
                            detailRow(icon: "star", title: "Rating",
                                      value: rating.formatted(.number.precision(.fractionLength(1))))
                        }
                    }

                    if canMessageProvider {
                        Button(action: messageProvider) {
                            Group {
                                if isOpening {
                                    ProgressView().tint(.white)
                                } else {
                                    Label("Message provider", systemImage: "bubble.left.and.bubble.right")
                                }
                            }
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Color.phBrand, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .disabled(isOpening)
                    }
                }
                .padding(16)
            }
            .background(Color.phBackground.ignoresSafeArea())
            .navigationTitle("Activity")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Something went wrong", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func detailRow(icon: String, title: String, value: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(Color.phBrand)
                .frame(width: 20)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
    }

    private func messageProvider() {
        guard let user = session.currentUser, let uid = user.id else { return }
        isOpening = true
        Task {
            do {
                let chat = try await service.openProviderChat(activity: activity, explorerId: uid,
                                                              explorerName: user.fullName)
                onOpenChat?(chat)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
            isOpening = false
        }
    }
}
