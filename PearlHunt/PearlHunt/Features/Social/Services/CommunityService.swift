import Foundation
import FirebaseFirestore

@MainActor
enum F8CommunityService {
    private static var posts: CollectionReference {
        Firestore.firestore()
            .collection(FirestoreCollections.communityPosts)
    }

    private static func post(_ id: UUID) -> DocumentReference {
        posts.document(id.uuidString)
    }

    private static func comments(_ postID: UUID) -> CollectionReference {
        post(postID).collection("comments")
    }

    static func ownPosts(uid: String) async throws -> [F8Post] {
        let snapshot = try await posts
            .whereField("authorID", isEqualTo: uid)
            .getDocuments()
        return try snapshot.documents.map { try $0.data(as: F8Post.self) }
    }

    static func friendsOnlyPosts(uid: String) async throws -> [F8Post] {
        let snapshot = try await posts
            .whereField("authorID", isEqualTo: uid)
            .whereField("tag", isEqualTo: "Friends only")
            .getDocuments()
        return try snapshot.documents.map { try $0.data(as: F8Post.self) }
    }

    static func publicPosts() async throws -> [F8Post] {
        let snapshot = try await posts
            .whereField("tag", in: ["Public", "Event highlight"])
            .getDocuments()
        return try snapshot.documents.map { try $0.data(as: F8Post.self) }
    }

    static func savePost(_ value: F8Post) async throws {
        let data = try Firestore.Encoder().encode(value)
        try await post(value.id).setData(data)
    }

    static func updatePost(_ value: F8Post) async throws {
        var fields: [String: Any] = [
            "caption": value.caption,
            "tag": value.tag,
            "edited": true
        ]
        if value.isHighlight {
            fields["highlightPhotoURLs"] = value.highlightPhotoURLs ?? []
        }
        try await post(value.id).updateData(fields)
    }

    static func deletePost(_ id: UUID) async throws {
        try await post(id).delete()
    }

    static func loadLikes(_ id: UUID) async throws -> Set<String> {
        let snapshot = try await post(id).collection("likes").getDocuments()
        return Set(snapshot.documents.map { $0.documentID })
    }

    static func setLike(_ id: UUID, uid: String, liked: Bool) async throws -> Set<String> {
        let like = post(id).collection("likes").document(uid)
        if liked {
            try await like.setData([
                "userID": uid,
                "createdAt": FieldValue.serverTimestamp()
            ])
        } else {
            try await like.delete()
        }
        return try await loadLikes(id)
    }

    static func loadCommentDocuments(_ id: UUID) async throws -> [QueryDocumentSnapshot] {
        let snapshot = try await comments(id).getDocuments()
        return snapshot.documents
    }

    static func saveComment(_ value: F8Comment, postID: UUID) async throws {
        let data = try Firestore.Encoder().encode(value)
        try await comments(postID).document(value.id.uuidString).setData(data)
    }

    static func editComment(_ value: F8Comment, postID: UUID) async throws {
        try await comments(postID).document(value.id.uuidString).updateData([
            "text": value.text, "edited": true
        ])
    }

    static func loadCommentLikes(_ id: UUID, postID: UUID) async throws -> Set<String> {
        let snapshot = try await comments(postID).document(id.uuidString)
            .collection("likes").getDocuments()
        return Set(snapshot.documents.map { $0.documentID })
    }

    static func setCommentLike(_ id: UUID, postID: UUID, uid: String, liked: Bool) async throws -> Set<String> {
        let ref = comments(postID).document(id.uuidString).collection("likes").document(uid)
        if liked {
            try await ref.setData(["userID": uid, "createdAt": FieldValue.serverTimestamp()])
        } else {
            try await ref.delete()
        }
        return try await loadCommentLikes(id, postID: postID)
    }

    static func deleteComment(_ id: UUID, postID: UUID) async throws {
        try await comments(postID).document(id.uuidString).updateData([
            "deleted": true,
            "text": "",
            "edited": false
        ])
    }

    static func postReports(_ id: UUID) -> CollectionReference {
        post(id).collection("reports")
    }

    static func commentReports(_ id: UUID, postID: UUID) -> CollectionReference {
        comments(postID).document(id.uuidString).collection("reports")
    }

    static func uploadPhoto(_ data: Data) async throws -> String {
        let url = try await CloudinaryService.shared.uploadImage(data, folder: "posts")
        return url.absoluteString
    }
}

