import Foundation

enum F8CommentThreadLogic {
    static func timestamp(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        let elapsed = max(0, Int(now.timeIntervalSince(date)))
        if elapsed < 60 { return "\(elapsed)s ago" }
        if elapsed < 3600 { return "\(elapsed / 60)m" }
        if elapsed < 86400 { return "\(elapsed / 3600)h" }
        let days = elapsed / 86400
        if days < 7 { return "\(days)d" }
        if days < 28 { return "\(days / 7)w" }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = calendar.component(.year, from: date) == calendar.component(.year, from: now)
            ? "MM-dd" : "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    static func postTimestamp(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        let elapsed = max(0, now.timeIntervalSince(date))
        let days = max(0, calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0)
        if days >= 28 {
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = calendar.component(.year, from: date) == calendar.component(.year, from: now)
                ? "MM-dd" : "yyyy-MM-dd"
            return formatter.string(from: date)
        }
        if days >= 7 { return "\(days / 7)w" }
        if days > 0 { return "\(days)d" }
        if elapsed < 60 { return "Just now" }
        if elapsed < 3600 { return "\(Int(elapsed / 60))m" }
        return "\(Int(elapsed / 3600))h"
    }

    static func canEdit(_ date: Date, now: Date) -> Bool {
        now.timeIntervalSince(date) < 300
    }

    static func sorted(_ comments: [F8Comment], newestFirst: Bool = false) -> [F8Comment] {
        comments.sorted {
            if $0.createdAt == $1.createdAt { return $0.id.uuidString < $1.id.uuidString }
            return newestFirst ? $0.createdAt > $1.createdAt : $0.createdAt < $1.createdAt
        }
    }

    // Resolve a single earlier name match without database writes.
    static func parentMap(_ comments: [F8Comment]) -> [UUID: UUID] {
        let ids = Set(comments.map(\.id))
        var result: [UUID: UUID] = [:]
        let byName = Dictionary(grouping: comments, by: \.authorName)
        for comment in comments {
            if let parent = comment.replyToID, parent != comment.id, ids.contains(parent) {
                result[comment.id] = parent
            } else if let root = comment.threadRootID, root != comment.id, ids.contains(root) {
                result[comment.id] = root
            } else if comment.replyToID == nil, comment.threadRootID == nil,
                      let name = comment.replyToName, !name.isEmpty {
                let matches = (byName[name] ?? []).filter {
                    $0.id != comment.id && $0.createdAt < comment.createdAt
                }
                if matches.count == 1, let parent = matches.first {
                    result[comment.id] = parent.id
                }
            }
        }
        // Defensive against malformed or cyclic legacy data.
        for id in ids {
            var seen: Set<UUID> = [id]
            var current = id
            while let parent = result[current] {
                if !seen.insert(parent).inserted {
                    result.removeValue(forKey: id)
                    break
                }
                current = parent
            }
        }
        return result
    }

    static func rootID(for id: UUID, parents: [UUID: UUID]) -> UUID {
        var current = id
        var seen: Set<UUID> = [id]
        while let parent = parents[current], seen.insert(parent).inserted { current = parent }
        return current
    }

    static func replies(root: UUID, comments: [F8Comment], parents: [UUID: UUID], creatorID: String?) -> [F8Comment] {
        let groups = Dictionary(grouping: comments.filter { parents[$0.id] != nil }) { parents[$0.id]! }
        var direct = sorted(groups[root] ?? [])
        // Put the first direct creator reply first, then keep related conversations together.
        if let creatorID, let index = direct.firstIndex(where: {
            !$0.isDeleted && $0.authorID == creatorID
            && ($0.replyToID == root || ($0.replyToID == nil && parents[$0.id] == root))
        }) {
            let preview = direct.remove(at: index)
            direct.insert(preview, at: 0)
        }
        var result: [F8Comment] = []
        var visited: Set<UUID> = [root]
        func visit(_ comment: F8Comment) {
            guard visited.insert(comment.id).inserted else { return }
            result.append(comment)
            for child in sorted(groups[comment.id] ?? [], newestFirst: true) { visit(child) }
        }
        for reply in direct { visit(reply) }
        return result
    }
}
