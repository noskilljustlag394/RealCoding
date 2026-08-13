import Foundation
import Combine

/// Remembers which assets have already been judged, so a second pass through the
/// library only shows photos you have never seen in the deck. Also keeps the
/// lifetime "freed" tally shown on the library screen.
final class ReviewStore: ObservableObject {
    private enum Key {
        static let kept = "swipeclean.keptIdentifiers"
        static let freedBytes = "swipeclean.freedBytes"
        static let deletedCount = "swipeclean.deletedCount"
    }

    @Published private(set) var keptIDs: Set<String>
    @Published private(set) var freedBytes: Int64
    @Published private(set) var deletedCount: Int

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored = defaults.array(forKey: Key.kept) as? [String] ?? []
        self.keptIDs = Set(stored)
        self.freedBytes = Int64(defaults.double(forKey: Key.freedBytes))
        self.deletedCount = defaults.integer(forKey: Key.deletedCount)
    }

    func isReviewed(_ id: String) -> Bool {
        keptIDs.contains(id)
    }

    func markKept(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        keptIDs.formUnion(ids)
        persistKept()
    }

    func unmarkKept(_ id: String) {
        guard keptIDs.contains(id) else { return }
        keptIDs.remove(id)
        persistKept()
    }

    /// Called after assets actually leave the library.
    func recordDeletion(count: Int, bytes: Int64) {
        deletedCount += count
        freedBytes += bytes
        defaults.set(deletedCount, forKey: Key.deletedCount)
        defaults.set(Double(freedBytes), forKey: Key.freedBytes)
    }

    func forgetProgress() {
        keptIDs.removeAll()
        persistKept()
    }

    func resetStats() {
        deletedCount = 0
        freedBytes = 0
        defaults.set(0, forKey: Key.deletedCount)
        defaults.set(0.0, forKey: Key.freedBytes)
    }

    private func persistKept() {
        defaults.set(Array(keptIDs), forKey: Key.kept)
    }
}
