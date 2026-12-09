import Foundation

public struct ScanResult: Sendable {
    public let entries: [UsageEntry]
    public let malformedLineCount: Int
}

/// Incrementally reads `*.jsonl` session logs under one or more root directories.
///
/// Remembers a byte offset per file, so each scan reads only what was appended since the
/// previous one (the log directory can be hundreds of MB). A trailing partial line is left
/// unread until it is complete. An actor, so offsets are never touched concurrently.
public actor LogScanner {
    private static let chunkSize = 4 << 20
    private static let newline = UInt8(ascii: "\n")
    private static let resourceKeys: [URLResourceKey] = [
        .isRegularFileKey, .fileSizeKey, .contentModificationDateKey,
    ]

    private let roots: [URL]
    private var offsets: [String: UInt64] = [:]

    public init(roots: [URL]) {
        self.roots = roots
    }

    /// - Parameter cutoff: files not modified since this date are skipped on first sight
    ///   (their current size is recorded so they are never re-read from the start).
    public func scan(modifiedSince cutoff: Date) -> ScanResult {
        var entries: [UsageEntry] = []
        var malformed = 0
        for url in logFiles() {
            guard let values = try? url.resourceValues(forKeys: Set(Self.resourceKeys)),
                  values.isRegularFile == true,
                  let fileSize = values.fileSize
            else { continue }

            let path = url.path
            let size = UInt64(fileSize)
            let known = offsets[path]
            if known == nil, let modified = values.contentModificationDate, modified < cutoff {
                offsets[path] = size
                continue
            }
            // A file that shrank was rewritten: start over.
            let start = (known ?? 0) <= size ? (known ?? 0) : 0
            guard start < size else { continue }

            let read = readCompleteLines(of: url, from: start)
            offsets[path] = read.nextOffset
            entries.append(contentsOf: read.entries)
            malformed += read.malformedLineCount
        }
        return ScanResult(entries: entries, malformedLineCount: malformed)
    }

    private func logFiles() -> [URL] {
        let fileManager = FileManager.default
        return roots.flatMap { root -> [URL] in
            guard let enumerator = fileManager.enumerator(
                at: root,
                includingPropertiesForKeys: Self.resourceKeys,
                options: [.skipsHiddenFiles]
            ) else { return [] }
            return enumerator.compactMap { $0 as? URL }.filter { $0.pathExtension == "jsonl" }
        }
    }

    private func readCompleteLines(
        of url: URL,
        from offset: UInt64
    ) -> (entries: [UsageEntry], malformedLineCount: Int, nextOffset: UInt64) {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return ([], 0, offset) }
        defer { try? handle.close() }
        do {
            try handle.seek(toOffset: offset)
        } catch {
            return ([], 0, offset)
        }

        var entries: [UsageEntry] = []
        var malformed = 0
        var consumed: UInt64 = 0
        var buffer = Data()

        while let chunk = try? handle.read(upToCount: Self.chunkSize), !chunk.isEmpty {
            buffer.append(chunk)
            guard let lastNewline = buffer.lastIndex(of: Self.newline) else { continue }

            let complete = buffer[buffer.startIndex...lastNewline]
            for line in complete.split(separator: Self.newline, omittingEmptySubsequences: true) {
                switch LogParser.parse(line: Data(line)) {
                case .entry(let entry): entries.append(entry)
                case .malformed: malformed += 1
                case .skipped: break
                }
            }
            consumed += UInt64(complete.count)
            buffer = Data(buffer[buffer.index(after: lastNewline)...])
        }
        return (entries, malformed, offset + consumed)
    }
}
