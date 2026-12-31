import SwiftUI
import FirebaseFirestore

/// F5 · Settings → Liked posts — Hadi Abbas
/// Every Feed post (F8) you liked, newest first. Tap the heart to unlike.
///
/// Liking a post also adds its id to `users/{uid}.likedPostIds` (F8CommunityService.setLike),
/// so this screen reads one list plus the posts themselves. The first time it opens for an
/// older account (no list yet), it finds your earlier likes once and saves the list.
struct LikedPostsView: View {
    @Environment(SessionStore.self) private var session
    @State private var posts: [F8Post] = []
    @State private var isLoading = false
    @State private var loaded = false
    @State private var errorMessage: String?
    @State private var unliking: UUID?

    private var db: Firestore { Firestore.firestore() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle")
                        .font(.phFootnote).foregroundStyle(Color.phBrand)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .phCard()
                }

                if isLoading && !loaded {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, PHSpacing.xl)
                } else if posts.isEmpty && loaded {
                    VStack(spacing: PHSpacing.s) {
                        Image(systemName: "heart")
                            .font(.system(size: 30))
                            .foregroundStyle(Color.phBrand)
                            .frame(width: 76, height: 76)
                            .background(Color.phBrandTint, in: Circle())
                        Text("No liked posts yet").font(.phHeadline).foregroundStyle(Color.phInk)
                        Text("Tap the heart on a post in the Feed and it shows up here.")
                            .font(.phSubhead).foregroundStyle(Color.phInk2)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, PHSpacing.xl)
                } else {
                    Text("\(posts.count) post\(posts.count == 1 ? "" : "s")")
                        .font(.phFootnote).foregroundStyle(Color.phInk2)
                    ForEach(posts) { post in
                        card(post)
                    }
                }
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .navigationTitle("Liked posts")
        .navigationBarTitleDisplayMode(.inline)
        .task { if !loaded { await load() } }
        .refreshable { await load() }
    }

    // MARK: Card

    private func card(_ post: F8Post) -> some View {
        VStack(alignment: .leading, spacing: PHSpacing.s) {
            HStack(spacing: 10) {
                ChatAvatar(name: post.name, seed: post.authorID ?? post.id.uuidString, size: 38)
                VStack(alignment: .leading, spacing: 1) {
                    Text(post.name).font(.phHeadline).foregroundStyle(Color.phInk)
                    Text(post.createdAt.formatted(.relative(presentation: .named)))
                        .font(.phCaption).foregroundStyle(Color.phInk2)
                }
                Spacer()
                if post.isHighlight {
                    Text("Event highlight")
                        .font(.caption.weight(.semibold)).foregroundStyle(Color.phBrand)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(Color.phBrandTint, in: RoundedRectangle(cornerRadius: PHRadius.s))
                }
            }

            if let title = post.activityTitle ?? post.eventName, !title.isEmpty {
                Label(title, systemImage: post.isHighlight ? "calendar" : "sparkles")
                    .font(.phSubhead.weight(.semibold)).foregroundStyle(Color.phInk)
            }

            picture(post)

            if !post.caption.isEmpty {
                Text(post.caption).font(.phBody).foregroundStyle(Color.phInk)
            }

            HStack {
                Button {
                    Task { await unlike(post) }
                } label: {
                    Label("Liked", systemImage: "heart.fill")
                        .font(.phSubhead.weight(.semibold))
                        .foregroundStyle(Color.phBrand)
                        .frame(minHeight: 44)
                }
                .disabled(unliking == post.id)
                .accessibilityLabel("Unlike")
                .accessibilityHint("Removes this post from your liked posts")
                Spacer()
                // Likes are counted in the post's likes subcollection, so the saved number can be 0;
                // every post here has at least my like.
                let likes = max(post.likedBy.isEmpty ? post.likes : post.likedBy.count, 1)
                Text("\(likes) like\(likes == 1 ? "" : "s")")
                    .font(.phFootnote).foregroundStyle(Color.phInk2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .phCard()
    }

    @ViewBuilder
    private func picture(_ post: F8Post) -> some View {
        if let url = post.highlightPhotoURLs?.first ?? post.activityPhotoURL, let link = URL(string: url) {
            AsyncImage(url: link) { phase in
                if case .success(let image) = phase {
                    image.resizable().scaledToFill()
                } else {
                    Color.phSand
                }
            }
            .frame(height: 170)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
        } else if let data = post.photos.first, let image = UIImage(data: data) {
            Image(uiImage: image).resizable().scaledToFill()
                .frame(height: 170)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
        }
    }

    // MARK: Loading

    private func load() async {
        guard let uid = session.currentUser?.id else { return }
        isLoading = true
        defer { isLoading = false; loaded = true }
        do {
            let userData = try await db.collection(FirestoreCollections.users).document(uid).getDocument().data() ?? [:]
            var ids: [String]
            if let saved = userData["likedPostIds"] as? [String] {
                ids = saved
            } else {
                ids = try await findEarlierLikes(uid: uid)
                try? await db.collection(FirestoreCollections.users).document(uid).updateData(["likedPostIds": ids])
            }
            posts = try await fetchPosts(ids: ids)
            errorMessage = nil
        } catch {
            errorMessage = "Couldn't load your liked posts. Pull down to try again."
        }
    }

    /// Posts by id, 30 per read. Posts that were deleted are skipped.
    private func fetchPosts(ids: [String]) async throws -> [F8Post] {
        let unique = Array(Set(ids))
        var result: [F8Post] = []
        for start in stride(from: 0, to: unique.count, by: 30) {
            let chunk = Array(unique[start..<min(start + 30, unique.count)])
            let snapshot = try await db.collection(FirestoreCollections.communityPosts)
                .whereField(FieldPath.documentID(), in: chunk)
                .getDocuments()
            result += snapshot.documents.compactMap { try? $0.data(as: F8Post.self) }
        }
        return result.sorted { $0.createdAt > $1.createdAt }
    }

    /// Only for accounts that liked posts before the list existed: checks the public posts once.
    private func findEarlierLikes(uid: String) async throws -> [String] {
        let snapshot = try await db.collection(FirestoreCollections.communityPosts)
            .whereField("tag", in: ["Public", "Event highlight"])
            .getDocuments()
        var liked: [String] = []
        for document in snapshot.documents {
            let like = try? await document.reference.collection("likes").document(uid).getDocument()
            if like?.exists == true { liked.append(document.documentID) }
        }
        return liked
    }

    private func unlike(_ post: F8Post) async {
        guard let uid = session.currentUser?.id else { return }
        unliking = post.id
        do {
            _ = try await F8CommunityService.setLike(post.id, uid: uid, liked: false)
            withAnimation { posts.removeAll { $0.id == post.id } }
        } catch {
            errorMessage = "Couldn't unlike. \(error.localizedDescription)"
        }
        unliking = nil
    }
}
