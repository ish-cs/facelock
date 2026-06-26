import CoreGraphics

/// Intersect a normalized rect with the unit square [0,1]×[0,1]; returns nil if
/// there is no overlap.
///
/// Vision face bounding boxes can extend slightly outside [0,1] (e.g. a negative
/// y origin when the face touches the frame edge). Passing such a box directly as
/// a `regionOfInterest` makes VNGenerateImageFeaturePrintRequest throw (Vision
/// code 14), which silently drops the face to "unknown" — the FaceLock lockout bug.
func clampedToUnitSquare(_ rect: CGRect) -> CGRect? {
    let clamped = rect.intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
    if clamped.isNull || clamped.width <= 0 || clamped.height <= 0 { return nil }
    return clamped
}
