import Foundation

/// A short check of what the learner already knows, offered after skills are added.
/// No marks are shown. Each answer settles more than one skill: a right answer shows its
/// prerequisites are known too, and a wrong one says the skills built on it are not.
public enum Diagnostic {
    public static let length = 8

    public enum Result: Sendable, Equatable {
        case right, wrong, dontKnow
        public init(score: Double) { self = score >= 0.8 ? .right : .wrong }
    }

    /// The next skill to ask about, or nil when the check is done. Picks the middle of the
    /// skills not yet settled, in dependency order, so each answer splits what is left.
    public static func next(_ keys: [String], state: TutorState, results: [String: Result],
                            length: Int = length) -> String? {
        guard results.count < length else { return nil }
        let order = dependencyOrder(keys, state: state)
        let settled = settledKeys(order, state: state, results: results)
        let open = order.filter { !settled.contains($0) }
        return open.isEmpty ? nil : open[open.count / 2]
    }

    /// Set starting mastery from the answers. Right answers make the skill and everything it
    /// depends on ready. Wrong answers and "I don't know" leave the prior. Attempts are not
    /// counted, so the skills still show as not started.
    public static func apply(_ results: [String: Result], into state: inout TutorState) {
        for (key, result) in results where result == .right {
            for k in [key] + ancestors(of: key, state: state) {
                var s = state.state(k)
                s.pKnown = max(s.pKnown, Mastery.readyAt)
                state.skillStates[k] = s
            }
        }
    }

    static func settledKeys(_ keys: [String], state: TutorState, results: [String: Result]) -> Set<String> {
        var settled = Set(results.keys)
        for (key, result) in results {
            switch result {
            case .right: settled.formUnion(ancestors(of: key, state: state))
            case .wrong, .dontKnow: settled.formUnion(keys.filter { ancestors(of: $0, state: state).contains(key) })
            }
        }
        return settled
    }

    /// Every skill `key` depends on, directly or through others.
    static func ancestors(of key: String, state: TutorState) -> Set<String> {
        var found = Set<String>()
        var stack = state.skills[key]?.prerequisites ?? []
        while let k = stack.popLast() {
            guard state.skills[k] != nil, found.insert(k).inserted else { continue }
            stack += state.skills[k]?.prerequisites ?? []
        }
        found.remove(key)
        return found
    }

    /// Prerequisites before the skills that need them, otherwise in the given order.
    static func dependencyOrder(_ keys: [String], state: TutorState) -> [String] {
        let wanted = Set(keys)
        var done = Set<String>()
        var out: [String] = []
        func visit(_ k: String, _ path: Set<String>) {
            guard wanted.contains(k), !done.contains(k), !path.contains(k) else { return }
            for p in state.skills[k]?.prerequisites ?? [] { visit(p, path.union([k])) }
            if done.insert(k).inserted { out.append(k) }
        }
        for k in keys { visit(k, []) }
        return out
    }
}
