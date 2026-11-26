//
//  CloudinaryService.swift
//  PearlHunt
//
//  Created by Moh’d Majeed on 25/11/2026.
//

import Foundation
import Cloudinary

final class CloudinaryService {
    static let shared = CloudinaryService()

    private let cloudinary = CLDCloudinary(
        configuration: CLDConfiguration(cloudName: CloudinaryConfig.cloudName, secure: true)
    )

    /// Uploads image data and returns its https URL.
    /// folder examples: "activities", "posts", "hobbylog", "profiles"
    func uploadImage(_ data: Data, folder: String) async throws -> URL {
        let params = CLDUploadRequestParams().setFolder("pearlhunt/\(folder)")
        return try await withCheckedThrowingContinuation { continuation in
            cloudinary.createUploader().upload(
                data: data,
                uploadPreset: CloudinaryConfig.uploadPreset,
                params: params,
                progress: nil,
                completionHandler: { result, error in
                    if let urlString = result?.secureUrl, let url = URL(string: urlString) {
                        continuation.resume(returning: url)
                    } else {
                        continuation.resume(throwing: error ?? URLError(.badServerResponse))
                    }
                }
            )
        }
    }
}
