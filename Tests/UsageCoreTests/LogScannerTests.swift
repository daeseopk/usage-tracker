import Foundation
import Testing
@testable import UsageCore

@Suite("LogScanner")
struct LogScannerTests {
    private let root: URL
    private let file: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let project = root.appendingPathComponent("-Users-me-project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        file = project.appendingPathComponent("session.jsonl")
        try Data().write(to: file)
    }

    private func line(id: String) -> String {
        #"{"type":"assistant","timestamp":"2026-12-08T09:00:00Z","requestId":"r","message":{"id":"\#(id)","model":"claude-opus-5-5","usage":{"input_tokens":1,"output_tokens":2}}}"#
    }

    private func append(_ text: String) throws {
        let handle = try FileHandle(forWritingTo: file)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(text.utf8))
    }

    @Test("reads only lines appended since the previous scan")
    func incremental() async throws {
        let scanner = LogScanner(roots: [root])
        try append(line(id: "a") + "\n")
        _ = await scanner.scan(modifiedSince: .distantPast)
        try append(line(id: "b") + "\n")
        let second = await scanner.scan(modifiedSince: .distantPast)
        #expect(second.entries.map(\.dedupKey) == ["b:r"])
    }

    @Test("holds back a partial trailing line until it is complete")
    func partialLine() async throws {
        let scanner = LogScanner(roots: [root])
        let full = line(id: "c")
        try append(String(full.prefix(40)))
        _ = await scanner.scan(modifiedSince: .distantPast)
        try append(String(full.dropFirst(40)) + "\n")
        let second = await scanner.scan(modifiedSince: .distantPast)
        #expect(second.entries.count == 1)
    }

    @Test("skips files older than the cutoff")
    func skipsOldFiles() async throws {
        try append(line(id: "old") + "\n")
        let scanner = LogScanner(roots: [root])
        let result = await scanner.scan(modifiedSince: .distantFuture)
        #expect(result.entries.isEmpty)
    }
}
