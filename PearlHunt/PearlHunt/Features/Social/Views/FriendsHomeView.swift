import SwiftUI
import UIKit
import UniformTypeIdentifiers
import PhotosUI

// MARK: - F8 Friends Home

struct F8FriendsHomeView: View {
    @Environment(SessionStore.self) private var session

    var body: some View {
        F8FriendsContent(session: session)
    }
}

private struct F8FriendsContent: View {
    let session: SessionStore
    @State private var model: F8FriendsViewModel
    /// The friend whose full profile is open (Hobby Log, badges, friends — PublicProfileView).
    @State private var viewingProfile: F8Friendship?
    @State private var pageProfileTarget: ProfileTarget?

    init(session: SessionStore) {
        self.session = session
        _model = State(initialValue: F8FriendsViewModel(session: session))
    }

    var body: some View {

        ScrollView {

            VStack(alignment: .leading, spacing: 16) {

                HStack {

                    Button("Find Friends") {
                        model.searchText = ""
                        model.searched = false
                        model.results = []
                        model.clearStatus()
                        model.page = .find
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.phBrand)

                    Button("Requests (\(model.received.count))") {
                        model.clearStatus()
                        model.page = .requests
                    }
                    .buttonStyle(.bordered)
                    .tint(.phBrand)
                }

                HStack {

                    ShareLink(
                        item: "Join me on PearlHunt! Search for \(session.currentUser?.fullName ?? "") in Find Friends."
                    ) {
                        Label(
                            "Invite friends",
                            systemImage: "square.and.arrow.up"
                        )
                    }

                    Spacer()

                    Button("Blocked users") {
                        model.clearStatus()
                        model.page = .blocked
                    }
                }
                .font(.phFootnote)
                .foregroundStyle(Color.phBrand)

                statusMessage

                Text("MY FRIENDS · \(model.friends.count)")
                    .font(.phCaption)
                    .foregroundStyle(Color.phInk2)

                if model.friends.isEmpty {
                    Text("No friends yet")
                        .foregroundStyle(Color.phInk2)
                        .frame(maxWidth: .infinity)
                        .padding(24)
                }

                ForEach(model.friends) { friend in

                    Button {
                        // Opens their full profile straight away (Hobby Log, badges, friends).
                        model.clearStatus()
                        viewingProfile = friend
                    } label: {

                        HStack {

                            personLabel(friend.otherName(for: model.uid))

                            Spacer()

                            Image(systemName: "chevron.right")
                                .foregroundStyle(Color.phInk2)
                        }
                        .phCard()
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
        }
        .phScreenBackground()
        .refreshable {
            await model.loadFriends()
        }
        .task(id: model.uid) {
            model.relationships = []
            await model.loadFriends()
        }
        .task(id: BlockList.shared.blockedIds) {
            await model.loadFriends()
        }
        // Their full profile. Reload afterwards in case you removed or blocked them there.
        .fullScreenCover(item: $viewingProfile, onDismiss: {
            Task { await model.loadFriends() }
        }) { friend in
            PublicProfileView(userId: friend.otherID(for: model.uid),
                              fallbackName: friend.otherName(for: model.uid))
        }
        .fullScreenCover(item: $model.page) { selected in

            ScrollView {

                VStack(alignment: .leading, spacing: 16) {

                    F8PageHeader(title: selected.title) {
                        model.clearStatus()
                        model.page = nil
                    }

                    statusMessage

                    switch selected {

                    case .find:
                        findFriendsView

                    case .requests:
                        requestsView

                    case .profile:
                        friendProfileView

                    case .blocked:
                        blockedView
                    }
                }
                .padding(20)
            }
            .phScreenBackground()
            .refreshable {
                await model.loadFriends()
            }
            .task {
                await model.loadFriends()
            }
            .task(id: BlockList.shared.blockedIds) {
                await model.loadFriends()
            }
            .fullScreenCover(item: $pageProfileTarget, onDismiss: {
                Task { await model.loadFriends() }
            }) { target in
                PublicProfileView(userId: target.id, fallbackName: target.name)
            }
        }
    }

    @ViewBuilder
    private var statusMessage: some View {

        if model.busy {
            ProgressView()
        }

        if let message = model.message {
            Text(message)
                .font(.phFootnote)
                .foregroundStyle(.green)
        }

        if let error = model.error {
            Text(error)
                .font(.phFootnote)
                .foregroundStyle(.red)
        }
    }

    private func initials(_ name: String) -> String {
        name.split(separator: " ")
            .prefix(2)
            .compactMap { $0.first }
            .map { String($0) }
            .joined()
            .uppercased()
    }

    private func personLabel(_ name: String) -> some View {

        HStack(spacing: 12) {

            Text(initials(name))
                .font(.phCaption)
                .foregroundStyle(Color.phBrand)
                .frame(width: 42, height: 42)
                .background(
                    Color.phBrand.opacity(0.10),
                    in: Circle()
                )

            Text(name)
                .font(.phHeadline)
                .foregroundStyle(Color.phInk)
        }
    }

    private func profileLabel(_ name: String, uid: String, available: Bool = true) -> some View {
        Button {
            if available && !uid.isEmpty && !BlockList.shared.isBlocked(uid) {
                pageProfileTarget = ProfileTarget(id: uid, name: name)
            }
        } label: {
            personLabel(name)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!available || uid.isEmpty || BlockList.shared.isBlocked(uid))
        .accessibilityLabel("View profile of " + name)
    }

    // MARK: - Find Friends

    private var findFriendsView: some View {

        VStack(alignment: .leading, spacing: 12) {

            TextField("Search by name", text: $model.searchText)
                .textFieldStyle(.roundedBorder)
                .onSubmit {
                    model.searchUsers()
                }

            F8ActionButton(title: "Search") {
                model.searchUsers()
            }

            if model.searched && model.results.isEmpty {
                Text("No users found")
                    .foregroundStyle(Color.phInk2)
            }

            ForEach(model.results) { person in

                let relationship = model.relationships.first {
                    $0.memberIDs.contains(person.id)
                }

                HStack {

                    profileLabel(person.name, uid: person.id,
                                 available: relationship?.status != "blocked")

                    Spacer(minLength: 0)

                    if BlockList.shared.isBlocked(person.id) {
                        Text("Unavailable")
                            .font(.phCaption)
                            .foregroundStyle(Color.phInk2)
                    } else if let relationship {

                        Text(
                            relationship.status == "accepted"
                            ? "Friends"
                            : relationship.status == "blocked"
                            ? "Unavailable"
                            : "Pending"
                        )
                        .font(.phCaption)
                        .foregroundStyle(Color.phInk2)

                    } else {

                        Button("Add") {
                            model.sendRequest(to: person)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.phBrand)
                        .disabled(model.busy)
                    }

                    if relationship?.status != "blocked" && !BlockList.shared.isBlocked(person.id) {

                        Menu {

                            Button("Block user", role: .destructive) {
                                model.personToBlock = person
                                model.showBlockConfirmation = true
                            }

                        } label: {

                            Image(systemName: "ellipsis")
                                .foregroundStyle(Color.phInk)

                        }
                        .accessibilityLabel("User options")
                        .disabled(model.busy)
                    }
                }
                .phCard()
            }
        }
        .alert(
            "Block user?",
            isPresented: $model.showBlockConfirmation,
            presenting: model.personToBlock
        ) { person in

            Button("Block", role: .destructive) {
                model.blockUser(person)
            }

            Button("Cancel", role: .cancel) {}

        } message: { person in

            Text("Are you sure you want to block \(person.name)?")
        }
    }

    // MARK: - Friend Requests

    private var requestsView: some View {

        VStack(alignment: .leading, spacing: 12) {

            Picker("Requests", selection: $model.requestTab) {

                Text("Received (\(model.received.count))")
                    .tag(0)

                Text("Sent (\(model.sent.count))")
                    .tag(1)
            }
            .pickerStyle(.segmented)

            let requests = model.requestTab == 0 ? model.received : model.sent

            if requests.isEmpty {
                Text("No friend requests")
                    .foregroundStyle(Color.phInk2)
                    .frame(maxWidth: .infinity)
                    .padding(24)
            }

            ForEach(requests) { request in

                VStack(alignment: .leading, spacing: 12) {

                    profileLabel(request.otherName(for: model.uid),
                                 uid: request.otherID(for: model.uid))

                    Text(request.createdAt.formatted(
                        date: .abbreviated,
                        time: .omitted
                    ))
                    .font(.phCaption)
                    .foregroundStyle(Color.phInk2)

                    HStack {

                        if model.requestTab == 0 {

                            Button("Accept") {
                                model.changeRequest(
                                    request,
                                    accept: true
                                )
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.phBrand)

                            Button("Decline") {
                                model.changeRequest(
                                    request,
                                    accept: false
                                )
                            }
                            .buttonStyle(.bordered)

                        } else {

                            Button("Cancel") {
                                model.changeRequest(
                                    request,
                                    accept: false
                                )
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .disabled(model.busy)
                }
                .frame(
                    maxWidth: .infinity,
                    alignment: .leading
                )
                .phCard()
            }
        }
    }

    // MARK: - Friend Profile

    @ViewBuilder
    private var friendProfileView: some View {

        if let friend = model.selectedFriend {

            VStack(spacing: 16) {

                Text(initials(friend.otherName(for: model.uid)))
                    .font(.phTitle1)
                    .foregroundStyle(Color.phBrand)
                    .frame(width: 90, height: 90)
                    .background(
                        Color.phBrand.opacity(0.10),
                        in: Circle()
                    )

                Text(friend.otherName(for: model.uid))
                    .font(.phTitle2)
                    .foregroundStyle(Color.phInk)

                Label("Friends", systemImage: "person.2")
                    .font(.phFootnote)
                    .foregroundStyle(Color.phInk2)

                F8ActionButton(
                    title: "Friend options",
                    primary: false
                ) {
                    model.showOptions = true
                }
            }
            .frame(maxWidth: .infinity)
            .phCard()
            .confirmationDialog(
                "Friend options",
                isPresented: $model.showOptions,
                titleVisibility: .visible
            ) {

                Button("Remove friend", role: .destructive) {
                    model.manageFriend(friend, block: false)
                }

                Button("Block user", role: .destructive) {
                    model.manageFriend(friend, block: true)
                }

                Button("Cancel", role: .cancel) {}
            }
        }
    }

    // MARK: - Blocked Users

    private var blockedView: some View {

        VStack(alignment: .leading, spacing: 12) {

            if model.blocked.isEmpty {

                Text("No blocked users")
                    .foregroundStyle(Color.phInk2)
                    .padding(24)
            }

            ForEach(model.blocked) { person in

                HStack {

                    personLabel(
                        person.name
                    )

                    Spacer()

                    Button("Unblock") {
                        model.unblock(person)
                    }
                    .buttonStyle(.bordered)
                    .disabled(model.busy)
                }
                .phCard()
            }
        }
    }

}
