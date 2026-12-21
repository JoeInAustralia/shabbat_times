import Foundation

/// The threshold is a display policy, not a halachic boundary.
public enum TravelCheck: Equatable, Sendable {
    case nearby, away, unverified

    public static func classify(distanceMetres: Double, accuracyMetres: Double,
                                thresholdMetres: Double = 25_000) -> Self {
        guard distanceMetres.isFinite, distanceMetres >= 0,
              accuracyMetres.isFinite, accuracyMetres >= 0,
              thresholdMetres.isFinite, thresholdMetres > 0 else { return .unverified }
        if distanceMetres + accuracyMetres <= thresholdMetres { return .nearby }
        if distanceMetres - accuracyMetres > thresholdMetres { return .away }
        return .unverified
    }
}
