import Foundation

/// Skills found in new material, which the learner can rename, merge or remove before
/// they join the skill map.
public struct SkillReview: Sendable, Equatable {
    public private(set) var skills: [Skill]
    let mapKeys: Set<String>
    var renamed: Set<String> = []

    public init(found: [Skill], map: TutorState) {
        skills = found
        mapKeys = Set(map.skills.keys)
    }

    /// The skill is already in the map; adding it again only adds examples.
    public func isInMap(_ key: String) -> Bool { mapKeys.contains(key) }

    public mutating func rename(_ key: String, to title: String) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, let i = skills.firstIndex(where: { $0.key == key }) else { return }
        skills[i].title = title
        renamed.insert(key)
    }

    public mutating func remove(_ key: String) {
        skills.removeAll { $0.key == key }
        for i in skills.indices { skills[i].prerequisites.removeAll { $0 == key } }
    }

    /// Fold `key` into `target`, which is another found skill or one already in the map.
    public mutating func merge(_ key: String, into target: String) {
        guard key != target, let i = skills.firstIndex(where: { $0.key == key }) else { return }
        let source = skills.remove(at: i)
        if let j = skills.firstIndex(where: { $0.key == target }) {
            skills[j].examples = Array((skills[j].examples + source.examples).prefix(8))
            skills[j].prerequisites += source.prerequisites.filter { !skills[j].prerequisites.contains($0) }
        } else if mapKeys.contains(target) {
            var moved = source
            moved.key = target
            skills.append(moved)
        } else {
            skills.insert(source, at: i)
            return
        }
        for k in skills.indices {
            skills[k].prerequisites = skills[k].prerequisites
                .map { $0 == key ? target : $0 }
                .filter { $0 != skills[k].key }
            var seen = Set<String>()
            skills[k].prerequisites = skills[k].prerequisites.filter { seen.insert($0).inserted }
        }
    }

    /// Add the reviewed skills to the map and return their keys.
    @discardableResult
    public func apply(to state: inout TutorState) -> [String] {
        state.merge(skills)
        for key in renamed {
            if let s = skills.first(where: { $0.key == key }) { state.skills[key]?.title = s.title }
        }
        return skills.map(\.key)
    }
}
