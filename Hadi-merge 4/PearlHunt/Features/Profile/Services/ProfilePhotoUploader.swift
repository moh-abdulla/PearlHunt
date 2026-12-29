import UIKit

/// F5: uploads profile photos and provider documents to Cloudinary
/// (same team CloudinaryConfig and uploader as chat photos, different folders).
@MainActor
enum ProfilePhotoUploader {
    static func uploadProfilePhoto(_ image: UIImage) async throws -> String {
        try await upload(image, folder: "pearlhunt/profiles", maxDimension: 800)
    }

    static func uploadDocument(_ image: UIImage) async throws -> String {
        try await upload(image, folder: "pearlhunt/provider-documents", maxDimension: 2000)
    }

    private static func upload(_ image: UIImage, folder: String, maxDimension: CGFloat) async throws -> String {
        guard let data = ChatImageCompressor.jpegData(from: image, maxDimension: maxDimension, quality: 0.8) else {
            throw ChatPhotoUploadError.badResponse
        }
        return try await ChatPhotoUploader().upload(jpegData: data,
                                                    cloudName: CloudinaryConfig.cloudName,
                                                    uploadPreset: CloudinaryConfig.uploadPreset,
                                                    folder: folder)
    }
}
