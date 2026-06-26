import Foundation

/// Owner vs stranger label for a single detected face.
enum FaceClass: Equatable { case owner, unknown }

/// Pure classification logic, split out from the Vision plumbing so the
/// threshold decision can be unit-tested without real images or embeddings.
struct FaceClassifier {
    /// Max feature-print distance (inclusive) still counted as the owner.
    var threshold: Float

    /// Classify one face by its minimum distance to any enrolled owner sample.
    /// `nil` distance means no enrollment / no comparable print -> unknown.
    func classify(minDistanceToOwner: Float?) -> FaceClass {
        guard let distance = minDistanceToOwner else { return .unknown }
        return distance <= threshold ? .owner : .unknown
    }

    /// Build a FrameResult from each detected face's min distance to the owner.
    func frameResult(faceDistances: [Float?]) -> FrameResult {
        var ownerPresent = false
        var unknownCount = 0
        for distance in faceDistances {
            switch classify(minDistanceToOwner: distance) {
            case .owner: ownerPresent = true
            case .unknown: unknownCount += 1
            }
        }
        return FrameResult(ownerPresent: ownerPresent, unknownCount: unknownCount,
                           faceCount: faceDistances.count)
    }
}
