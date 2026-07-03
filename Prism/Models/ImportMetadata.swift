import Foundation

struct ImportMetadata: Codable, Hashable {
    var durationSeconds: Double?
    var pixelWidth: Int
    var pixelHeight: Int
    var originalCodec: String?
    var transcodedCodec: String
    var fileSizeBytes: Int64
    var transcodeCompletedAt: Date?
}
