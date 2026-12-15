import Foundation

public enum MemoryPressure: String, Codable, Equatable, Sendable {
    case normal
    case warning
    case critical
}

public struct RetentionCandidate: Codable, Equatable, Sendable {
    public var id: UUID
    public var lastUsedAt: Date
    public var isProtected: Bool
    public var keepAlive: Bool
    public var isBusy: Bool

    public init(
        id: UUID = UUID(),
        lastUsedAt: Date = Date(),
        isProtected: Bool = false,
        keepAlive: Bool = false,
        isBusy: Bool = false
    ) {
        self.id = id
        self.lastUsedAt = lastUsedAt
        self.isProtected = isProtected
        self.keepAlive = keepAlive
        self.isBusy = isBusy
    }
}

public enum RetentionPolicy {
    /// Pass all retained views across every profile, not only the current
    /// workflow. The limit counts ordinary inactive views. The active view and
    /// explicit exceptions are outside that soft budget and are never evicted.
    /// This policy decides view ownership, not an exact WebKit memory ceiling.
    public static func evictions(
        candidates: [RetentionCandidate],
        activeTabID: UUID?,
        retainedLimit: Int,
        pressure: MemoryPressure
    ) -> [UUID] {
        let limit: Int
        switch pressure {
        case .normal: limit = max(0, retainedLimit)
        case .warning: limit = min(1, max(0, retainedLimit))
        case .critical: limit = 0
        }

        // Defensive coalescing never loses an exception if a caller supplies
        // the same view twice during a transition between workflows.
        var unique: [UUID: RetentionCandidate] = [:]
        for candidate in candidates {
            if var existing = unique[candidate.id] {
                existing.lastUsedAt = max(existing.lastUsedAt, candidate.lastUsedAt)
                existing.isProtected = existing.isProtected || candidate.isProtected
                existing.keepAlive = existing.keepAlive || candidate.keepAlive
                existing.isBusy = existing.isBusy || candidate.isBusy
                unique[candidate.id] = existing
            } else {
                unique[candidate.id] = candidate
            }
        }
        let eligible = unique.values.filter {
            $0.id != activeTabID && !$0.isProtected && !$0.keepAlive && !$0.isBusy
        }.sorted {
            if $0.lastUsedAt != $1.lastUsedAt { return $0.lastUsedAt < $1.lastUsedAt }
            return $0.id.uuidString < $1.id.uuidString
        }
        return eligible.prefix(max(0, eligible.count - limit)).map(\.id)
    }
}
