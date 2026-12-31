import Foundation
import ImageIO
import UniformTypeIdentifiers

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ MediaUploadService — unsigned image uploads straight to Cloudinary.      │
// │                                                                          │
// │ • No SDK, no API secret, no signature: a plain multipart POST using an   │
// │   UNSIGNED upload preset (see CloudinaryConfig).                         │
// │ • The client validates and shrinks the image first, but the real limits  │
// │   (allowed formats, transformation, folder) are enforced by the preset.  │
// │   Client checks are for good UX, not for security.                       │
// └──────────────────────────────────────────────────────────────────────────┘

// MARK: - Result & errors

/// What Cloudinary returns after an upload.
struct UploadedMedia: Equatable, Sendable {
    /// Cloudinary's `secure_url` (https). This is what we store in Firestore.
    let secureURL: URL
    /// Cloudinary's `public_id`. Needed later to find/delete the asset in the Cloudinary console.
    let publicID: String
    let width: Int
    let height: Int
    let bytes: Int
}

/// Every way an upload can fail.
enum MediaUploadError: LocalizedError, Equatable {
    case notConfigured
    case unreadableImage
    case unsupportedType
    case sourceTooLarge
    case tooLargeAfterCompression
    case offline
    case cancelled
    case rejected(String)
    case server(Int)
    case badResponse

    /// The message shown to the user for each failure.
    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Photo uploads aren't set up on this build."
        case .unreadableImage:
            return "That file couldn't be read as an image."
        case .unsupportedType:
            return "Please choose a JPEG, PNG, HEIC or WebP photo."
        case .sourceTooLarge:
            return "That photo is too large. Please choose one under 25 MB."
        case .tooLargeAfterCompression:
            return "That photo is still too large after shrinking. Please choose a different one."
        case .offline:
            return "You appear to be offline. Check your connection and try again."
        case .cancelled:
            return "Upload cancelled."
        case .rejected:
            return "The photo was rejected by the server. Please try a different photo."
        case .server:
            return "The photo service is having trouble. Please try again in a moment."
        case .badResponse:
            return "Got an unexpected reply from the photo service. Please try again."
        }
    }
}

// MARK: - Client-side rules

/// The rules for a photo: allowed types and sizes, and how it is made smaller.
enum AvatarRules {
    /// Reject anything bigger than this before even decoding it.
    static let maxSourceBytes = 25 * 1024 * 1024
    /// Reject absurd dimensions (decoding memory) — 40 megapixels.
    static let maxSourcePixels = 40_000_000
    /// Longest edge we upload. The preset's incoming transformation should also cap this.
    static let maxPixelSize = 1024
    static let jpegQuality = 0.8
    /// What we're willing to send after shrinking (Cloudinary's free-plan ceiling is 10 MB).
    static let maxUploadBytes = 5 * 1024 * 1024
    /// Types accepted from the photo picker. Detected from the file CONTENT, not its name.
    static let allowedTypes: [UTType] = [.jpeg, .png, .heic, .webP]

    /// Validates `data`, shrinks it to ≤ `maxPixelSize`, and re-encodes it as JPEG.
    /// Re-encoding also strips metadata such as GPS location. Pure CPU work: call off the main thread.
    static func prepare(_ data: Data) throws -> Data {
        guard data.count <= maxSourceBytes else { throw MediaUploadError.sourceTooLarge }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetCount(source) > 0,
              let cfType = CGImageSourceGetType(source),
              let type = UTType(cfType as String)
        else { throw MediaUploadError.unreadableImage }

        guard allowedTypes.contains(where: { type.conforms(to: $0) }) else {
            throw MediaUploadError.unsupportedType
        }

        // Pixel size without decoding the whole image.
        var longestEdge = maxPixelSize
        if let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
           let w = props[kCGImagePropertyPixelWidth] as? Int,
           let h = props[kCGImagePropertyPixelHeight] as? Int {
            guard w > 0, h > 0 else { throw MediaUploadError.unreadableImage }
            guard w * h <= maxSourcePixels else { throw MediaUploadError.sourceTooLarge }
            longestEdge = min(max(w, h), maxPixelSize)   // never upscale
        }

        let thumbOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,    // honour EXIF orientation
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: longestEdge,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions as CFDictionary) else {
            throw MediaUploadError.unreadableImage
        }

        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw MediaUploadError.unreadableImage
        }
        let encodeOptions: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: jpegQuality,
            kCGImageDestinationBackgroundColor: CGColor(gray: 1, alpha: 1),   // transparent PNG → white
        ]
        CGImageDestinationAddImage(destination, image, encodeOptions as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw MediaUploadError.unreadableImage }

        let jpeg = output as Data
        guard jpeg.count <= maxUploadBytes else { throw MediaUploadError.tooLargeAfterCompression }
        return jpeg
    }
}

// MARK: - Service

/// What the app needs from an upload service, so tests can use a fake one.
protocol MediaUploading: Sendable {
    /// Validates, shrinks and uploads an avatar. `progress` is called with 0…1 while the body is sent
    /// (from a background queue). Throws `MediaUploadError`.
    func uploadAvatar(_ imageData: Data, progress: @escaping @Sendable (Double) -> Void) async throws -> UploadedMedia
}

/// Uploads photos to Cloudinary.
final class MediaUploadService: MediaUploading {
    private let config: CloudinaryConfig?
    private let session: URLSession

    /// Uses the group's Cloudinary settings, unless a test gives others.
    init(config: CloudinaryConfig? = CloudinaryConfig.load(), session: URLSession = .shared) {
        self.config = config
        self.session = session
    }

    /// Checks and shrinks the photo, uploads it, and returns its address.
    func uploadAvatar(_ imageData: Data, progress: @escaping @Sendable (Double) -> Void) async throws -> UploadedMedia {
        guard let config else { throw MediaUploadError.notConfigured }

        // 1. Validate + shrink off the main thread.
        let jpeg = try await Task.detached(priority: .userInitiated) { () throws -> Data in
            try AvatarRules.prepare(imageData)
        }.value
        try Task.checkCancellation()

        // 2. Build the unsigned multipart request. Only `upload_preset` and `file` are sent:
        //    folder, formats and transformation all come from the preset, not from the client.
        let boundary = "wt-\(UUID().uuidString)"
        var request = URLRequest(url: config.uploadURL, timeoutInterval: 60)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"upload_preset\"\r\n\r\n\(config.uploadPreset)\r\n".utf8))
        body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"avatar.jpg\"\r\nContent-Type: image/jpeg\r\n\r\n".utf8))
        body.append(jpeg)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))

        // 3. Send, reporting progress.
        let result: (Data, URLResponse)
        do {
            result = try await session.upload(for: request, from: body, delegate: ProgressDelegate(progress))
        } catch is CancellationError {
            throw MediaUploadError.cancelled
        } catch let error as URLError {
            switch error.code {
            case .cancelled: throw MediaUploadError.cancelled
            case .notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotConnectToHost, .dataNotAllowed:
                throw MediaUploadError.offline
            default: throw MediaUploadError.server(error.errorCode)
            }
        }

        // 4. Interpret the reply.
        let (data, response) = result
        guard let http = response as? HTTPURLResponse else { throw MediaUploadError.badResponse }
        guard (200..<300).contains(http.statusCode) else {
            if (400..<500).contains(http.statusCode) {
                let message = (try? JSONDecoder().decode(ErrorEnvelope.self, from: data))?.error.message ?? ""
                throw MediaUploadError.rejected(message)   // e.g. "Format png not allowed" — logged, not shown
            }
            throw MediaUploadError.server(http.statusCode)
        }
        guard let decoded = try? JSONDecoder().decode(UploadResponse.self, from: data),
              let url = URL(string: decoded.secureURL),
              url.scheme == "https",
              url.absoluteString.hasPrefix(config.deliveryPrefix)   // must be OUR cloud (same check as the Firestore rule)
        else { throw MediaUploadError.badResponse }

        progress(1)
        return UploadedMedia(secureURL: url, publicID: decoded.publicID,
                             width: decoded.width ?? 0, height: decoded.height ?? 0, bytes: decoded.bytes ?? jpeg.count)
    }

    // MARK: Wire types

    /// The parts of Cloudinary's answer that the app reads.
    private struct UploadResponse: Decodable {
        let secureURL: String
        let publicID: String
        let width: Int?
        let height: Int?
        let bytes: Int?
        enum CodingKeys: String, CodingKey {
            case secureURL = "secure_url", publicID = "public_id", width, height, bytes
        }
    }

    /// Cloudinary's answer when something went wrong.
    private struct ErrorEnvelope: Decodable {
        struct Inner: Decodable { let message: String }
        let error: Inner
    }

    /// Reports how much of the photo has been sent, for the progress bar.
    private final class ProgressDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
        private let handler: @Sendable (Double) -> Void
        init(_ handler: @escaping @Sendable (Double) -> Void) { self.handler = handler }

        func urlSession(_ session: URLSession, task: URLSessionTask, didSendBodyData bytesSent: Int64,
                        totalBytesSent: Int64, totalBytesExpectedToSend: Int64) {
            guard totalBytesExpectedToSend > 0 else { return }
            // Hold at 95% until the server confirms; the service reports 100% on success.
            handler(min(0.95, Double(totalBytesSent) / Double(totalBytesExpectedToSend)))
        }
    }
}
