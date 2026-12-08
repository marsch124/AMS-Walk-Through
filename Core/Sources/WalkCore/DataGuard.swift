import Foundation

// The pure rules behind "nothing is ever lost and a removal never comes back". No disk here: the Store calls
// these and they are tested.
// Removed records keep their tombstone for good and are never purged: an old device can then never bring one back.

public extension WalkData {
    /// How many of every kind, for proving a copy or a file.
    struct Counts: Equatable {
        public var steps = 0, lists = 0, runs = 0, unreadable = 0
    }
    var counts: Counts { Counts(steps: steps.count, lists: lists.count, runs: runs.count, unreadable: unreadableSteps.count + unreadableLists.count + unreadableRuns.count) }
    /// True when there is no record of any kind and the week plan and the board were never set.
    /// A file that holds nothing is never written: it could only ever replace something.
    var holdsNothing: Bool { counts == Counts() && week.modifiedAt.timeIntervalSince1970 == 0 && board.modifiedAt.timeIntervalSince1970 == 0 }
    /// No record of any kind (removed ones count: they are what carries a removal to the other devices).
    var isEmpty: Bool { counts == Counts() }
}

public enum DataGuard {
    public struct Restored: Equatable {
        public var data: WalkData
        /// Records that exist now but not in the copy: they are removed (with a tombstone), visibly.
        public var removed: Int
        public var broughtBack: Int
    }

    /// Everything as it was in a safety copy, in a form that HOLDS on every device: each restored record is stamped
    /// "now", so it wins over the newer (unwanted) versions the other devices still have; what exists now but not in
    /// the copy is removed with a tombstone, never silently.
    public static func restored(copy: WalkData, current: WalkData, now: Date = .stamp) -> Restored {
        var out = copy
        var removed = 0, back = 0
        func go<T: Record>(_ path: WritableKeyPath<WalkData, [T]>) {
            var list = copy[keyPath: path]
            let inCopy = Set(list.map(\.id))
            for i in list.indices { list[i].meta.modifiedAt = now; if !list[i].isRemoved { back += 1 } }
            for var r in current[keyPath: path] where !inCopy.contains(r.id) {
                if !r.isRemoved { removed += 1; r.meta.deletedAt = now }
                r.meta.modifiedAt = now
                list.append(r)
            }
            out[keyPath: path] = list
        }
        go(\.steps); go(\.lists); go(\.runs)
        out.week.modifiedAt = now
        out.board.modifiedAt = now
        let both = WalkData.merged(current, copy)
        out.unreadableSteps = both.unreadableSteps; out.unreadableLists = both.unreadableLists; out.unreadableRuns = both.unreadableRuns
        out.format = max(copy.format, current.format)
        return Restored(data: out, removed: removed, broughtBack: back)
    }

    /// The proof before a file is written: the bytes decode again and hold the same number of every kind of record
    /// as what is in memory. Nothing that fails this is written.
    public static func bytesHold(_ bytes: Data, _ data: WalkData) -> Bool {
        guard let back = try? JSONDecoder.app.decode(WalkData.self, from: bytes) else { return false }
        return back.counts == data.counts
    }
}
