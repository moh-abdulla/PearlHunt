import SwiftUI

/// Prototype: Notifications_Hadi_202402220
/// Every in-app notification, newest first: "New" (unread) and "Earlier".
/// Opened from the bell on the Profile / Account tab (Explorers, Providers and Hosts).
struct NotificationsInboxView: View {
    @Environment(SessionStore.self) private var session
    @State private var store = NotificationsStore()

    private var newItems: [AppNotification] { store.items.filter { !$0.read } }
    private var earlierItems: [AppNotification] { store.items.filter { $0.read } }

    var body: some View {
        Group {
            if store.isLoading && session.currentUser != nil {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if store.items.isEmpty {
                EmptyStateView(systemImage: "bell",
                               title: "No notifications yet",
                               message: "Booking updates, new friends, badges and group invites will show up here.")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    if !newItems.isEmpty {
                        Section("New") {
                            ForEach(newItems) { row($0) }
                        }
                    }
                    if !earlierItems.isEmpty {
                        Section("Earlier") {
                            ForEach(earlierItems) { row($0) }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
        }
        .phScreenBackground()
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !newItems.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Mark all read") {
                        Task { await store.markAllRead() }
                    }
                    .font(.subheadline)
                }
            }
        }
        .task(id: session.currentUser?.id) {
            if let uid = session.currentUser?.id { store.start(uid: uid) }
        }
        // Leaving the screen marks everything as seen.
        .onDisappear { Task { await store.markAllRead() } }
    }

    private func row(_ item: AppNotification) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: item.icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.phBrand)
                .frame(width: 36, height: 36)
                .background(Color.phBrandTint, in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.subheadline.weight(item.read ? .regular : .semibold))
                    .foregroundStyle(Color.phInk)
                if let body = item.body, !body.isEmpty {
                    Text(body)
                        .font(.footnote)
                        .foregroundStyle(Color.phInk2)
                }
                Text(item.createdAt, format: .relative(presentation: .named))
                    .font(.caption)
                    .foregroundStyle(Color.phInk3)
            }
            Spacer(minLength: 0)
            if !item.read {
                Circle().fill(Color.phBrand).frame(width: 8, height: 8).padding(.top, 6)
            }
        }
        .padding(.vertical, 4)
        .listRowBackground(Color.phSurface)
        .swipeActions {
            Button(role: .destructive) {
                Task { await store.delete(item) }
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The bell for the Profile / Account tab, with a red dot when there's something new.
struct NotificationsBellButton: View {
    @Environment(SessionStore.self) private var session
    @State private var store = NotificationsStore()

    var body: some View {
        NavigationLink {
            NotificationsInboxView()
        } label: {
            Image(systemName: "bell")
                .overlay(alignment: .topTrailing) {
                    if store.unreadCount > 0 {
                        Circle().fill(Color.phBrand).frame(width: 8, height: 8).offset(x: 3, y: -2)
                    }
                }
                .frame(minWidth: 44, minHeight: 44)
        }
        .accessibilityLabel(store.unreadCount > 0 ? "Notifications, \(store.unreadCount) new" : "Notifications")
        .task(id: session.currentUser?.id) {
            if let uid = session.currentUser?.id { store.start(uid: uid) }
        }
    }
}
