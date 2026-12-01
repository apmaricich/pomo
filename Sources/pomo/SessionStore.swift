import Foundation

/// Wrapper that encodes/decodes Date as ISO8601 string (needed because newer
/// Swift toolchains removed dateStrategy from JSONEncoder/JSONDecoder).
struct ISO8601Date: Codable, Comparable {
    let date: Date
    
    init(_ date: Date) {
        self.date = date
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let string = try container.decode(String.self)
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = formatter.date(from: string) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid ISO8601 date: \(string)")
        }
        self.date = date
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let string = formatter.string(from: date)
        try container.encode(string)
    }
    
    static func < (lhs: ISO8601Date, rhs: ISO8601Date) -> Bool {
        return lhs.date < rhs.date
    }
    
    static func == (lhs: ISO8601Date, rhs: ISO8601Date) -> Bool {
        return lhs.date == rhs.date
    }
}

final class SessionStore {
    /// Maximum number of sessions retained in the store.
    static let maxSessions = 500
    /// Maximum age of a retained session (sessions older than this are pruned).
    static let maxAge: TimeInterval = 90 * 24 * 60 * 60

    private let filePath: String
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    
    init(fileURL: URL? = nil) {
        if let fileURL = fileURL {
            self.filePath = fileURL.path
        } else {
            let configDir = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent(".config")
                .appendingPathComponent("pomo")
            self.filePath = configDir.appendingPathComponent("sessions.json").path
        }
    }
    
    /// Save a session by appending it to the store. Old sessions (older than
    /// 90 days) and sessions beyond the most recent 500 are pruned.
    func saveSession(_ session: Session) throws {
        var sessions = loadSessions()
        sessions.append(session)
        sessions = pruneSessions(sessions)
        
        let data = try encoder.encode(sessions)
        try atomicWrite(data, toPath: filePath)
    }
    
    /// Load all sessions from the store. Returns empty array if file doesn't exist.
    func loadSessions() -> [Session] {
        let url = URL(fileURLWithPath: filePath)
        guard FileManager.default.fileExists(atPath: filePath) else {
            return []
        }
        guard let data = try? Data(contentsOf: url),
              let sessions = try? decoder.decode([Session].self, from: data) else {
            FileHandle.standardError.write("Warning: could not decode sessions file at \(filePath); returning empty list\n".data(using: .utf8)!)
            return []
        }
        return sessions
    }
    
    /// Filter sessions overlapping a date range.
    func filterByPeriod(from start: Date, to end: Date) -> [Session] {
        let startWrapped = ISO8601Date(start)
        let endWrapped = ISO8601Date(end)
        return loadSessions().filter { session in
            session.startTime < endWrapped && session.endTime > startWrapped
        }
    }
    
    /// Prune sessions older than the age limit and keep only the most recent maxSessions.
    private func pruneSessions(_ sessions: [Session]) -> [Session] {
        let cutoff = Date().addingTimeInterval(-SessionStore.maxAge)
        let cutoffWrapped = ISO8601Date(cutoff)
        let recent = sessions.filter { session in
            session.endTime >= cutoffWrapped
        }
        // Keep the most recent maxSessions by endTime
        let sorted = recent.sorted { $0.endTime > $1.endTime }
        return Array(sorted.prefix(SessionStore.maxSessions)).sorted { $0.startTime < $1.startTime }
    }
    
    /// Atomic write: write via Data.write(.atomic), which is atomic on POSIX.
    private func atomicWrite(_ data: Data, toPath path: String) throws {
        let fileURL = URL(fileURLWithPath: path)
        
        // Ensure directory exists
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        
        try data.write(to: fileURL, options: .atomic)
    }
}
