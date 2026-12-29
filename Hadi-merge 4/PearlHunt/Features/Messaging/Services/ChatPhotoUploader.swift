import Foundation
import UIKit

// Uses the team's existing CloudinaryConfig (Services/Cloudinary/CloudinaryConfig.swift)
// for the cloud name and upload preset — nothing to fill in here.

nonisolated enum ChatPhotoUploadError: LocalizedError {
    case server(String)
    case badResponse

    var errorDescription: String? {
        switch self {
        case .server(let message): "Cloudinary: \(message)"
        case .badResponse: "The photo upload failed. Please try again."
        }
    }
}

private nonisolated struct CloudinarySuccessResponse: Decodable {
    let secure_url: String
}

private nonisolated struct CloudinaryErrorResponse: Decodable {
    struct Inner: Decodable { let message: String }
    let error: Inner
}

/// Uploads a JPEG to Cloudinary and returns its https URL.
nonisolated struct ChatPhotoUploader {
    static let folder = "pearlhunt/chat"

    func upload(jpegData: Data, cloudName: String, uploadPreset: String,
                folder: String = ChatPhotoUploader.folder) async throws -> String {
        guard let url = URL(string: "https://api.cloudinary.com/v1_1/\(cloudName)/image/upload") else {
            throw ChatPhotoUploadError.badResponse
        }
        let boundary = "PearlHunt-\(UUID().uuidString)"

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        func append(_ string: String) { body.append(Data(string.utf8)) }

        let fields = [
            "upload_preset": uploadPreset,
            "folder": folder
        ]
        for (name, value) in fields {
            append("--\(boundary)\r\n")
            append("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n")
            append("\(value)\r\n")
        }
        append("--\(boundary)\r\n")
        append("Content-Disposition: form-data; name=\"file\"; filename=\"photo.jpg\"\r\n")
        append("Content-Type: image/jpeg\r\n\r\n")
        body.append(jpegData)
        append("\r\n--\(boundary)--\r\n")

        let (data, response) = try await URLSession.shared.upload(for: request, from: body)

        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            if let error = try? JSONDecoder().decode(CloudinaryErrorResponse.self, from: data) {
                throw ChatPhotoUploadError.server(error.error.message)
            }
            throw ChatPhotoUploadError.badResponse
        }
        guard let result = try? JSONDecoder().decode(CloudinarySuccessResponse.self, from: data) else {
            throw ChatPhotoUploadError.badResponse
        }
        return result.secure_url
    }
}

/// Cloudinary can resize on the fly — we store the full URL and ask for a small version in bubbles.
nonisolated enum CloudinaryURL {
    static func thumbnail(_ url: String, width: Int = 600) -> String {
        url.replacingOccurrences(of: "/image/upload/",
                                 with: "/image/upload/c_limit,w_\(width),q_auto,f_auto/")
    }
}

/// "Photos are compressed before sending": shrink to max 1600 px and save as JPEG.
@MainActor
enum ChatImageCompressor {
    static func jpegData(from image: UIImage, maxDimension: CGFloat = 1600, quality: CGFloat = 0.7) -> Data? {
        let size = image.size
        let longest = max(size.width, size.height)
        guard longest > 0 else { return nil }
        let scale = longest > maxDimension ? maxDimension / longest : 1
        let target = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return resized.jpegData(compressionQuality: quality)
    }
}
