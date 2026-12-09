import Foundation
import Observation
import UsageCore

/// Owns the retained usage history and publishes a `UsageSnapshot` for the UI.
///
/// Rescans logs on file-system changes and on every tick (the user-set refresh interval,
/// 60 seconds by default; the tick also keeps time-based values such as "time until reset"
/// current). The official plan usage is polled on the tick only, never on file-system
/// events, to stay gentle on the API.
@MainActor
@Observable
final class UsageStore {
    /// 7-day stats plus one day of slack so a block crossing the boundary stays whole.
    private static let retention: TimeInterval = 8 * 24 * 60 * 60
    private static let rateLimitBackoff: TimeInterval = 5 * 60
    nonisolated private static let candidateRoots = [".claude/projects", ".config/claude/projects"]

    private(set) var snapshot: UsageSnapshot?
    private(set) var lastScanAt: Date?
    private(set) var malformedLineCount = 0
    private(set) var planUsage: PlanUsageState = .loading
    let roots: [URL]

    @ObservationIgnored private var entries: [UsageEntry] = []
    @ObservationIgnored private var seenKeys: Set<String> = []
    @ObservationIgnored private let scanner: LogScanner
    @ObservationIgnored private var watcher: DirectoryWatcher?
    @ObservationIgnored private var tickTask: Task<Void, Never>?
    @ObservationIgnored private var refreshInterval = RefreshInterval.stored()
    @ObservationIgnored private var scanTask: Task<Void, Never>?
    @ObservationIgnored private var needsRescan = false
    @ObservationIgnored private let planClient = PlanUsageClient()
    @ObservationIgnored private var planTask: Task<Void, Never>?
    @ObservationIgnored private var planBackoffUntil: Date?

    init(roots: [URL] = UsageStore.existingDefaultRoots()) {
        self.roots = roots
        self.scanner = LogScanner(roots: roots)
    }

    var hasLogDirectory: Bool { !roots.isEmpty }

    nonisolated static func existingDefaultRoots() -> [URL] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return candidateRoots
            .map { home.appendingPathComponent($0, isDirectory: true) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    func start() {
        guard tickTask == nil else { return }
        watcher = DirectoryWatcher(paths: roots.map(\.path)) { [weak self] in
            self?.refresh()
        }
        startTicker()
    }

    func setRefreshInterval(_ interval: RefreshInterval) {
        guard interval != refreshInterval else { return }
        refreshInterval = interval
        tickTask?.cancel()
        startTicker()
    }

    private func startTicker() {
        let interval = refreshInterval.duration
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                self?.refreshAll()
                do {
                    try await Task.sleep(for: interval)
                } catch {
                    return
                }
            }
        }
    }

    func refreshAll() {
        refresh()
        refreshPlanUsage()
    }

    func refreshPlanUsage() {
        guard planTask == nil else { return }
        if let until = planBackoffUntil, until > Date() { return }
        planTask = Task { [planClient] in
            let result: Result<PlanUsage, PlanUsageError>
            do throws(PlanUsageError) {
                result = .success(try await planClient.fetch())
            } catch {
                result = .failure(error)
            }
            applyPlanUsage(result)
        }
    }

    private func applyPlanUsage(_ result: Result<PlanUsage, PlanUsageError>) {
        planTask = nil
        switch result {
        case .success(let usage):
            planBackoffUntil = nil
            planUsage = .loaded(usage, fetchedAt: Date())
        case .failure(let error):
            if error == .rateLimited {
                planBackoffUntil = Date().addingTimeInterval(Self.rateLimitBackoff)
            }
            planUsage = .failed(error, lastKnown: planUsage.usage)
        }
    }

    func refresh() {
        guard scanTask == nil else {
            needsRescan = true
            return
        }
        let cutoff = Date().addingTimeInterval(-Self.retention)
        scanTask = Task { [scanner] in
            let result = await scanner.scan(modifiedSince: cutoff)
            apply(result, cutoff: cutoff)
        }
    }

    private func apply(_ result: ScanResult, cutoff: Date) {
        var keys = seenKeys
        let fresh = result.entries.filter { entry in
            guard let key = entry.dedupKey else { return true }
            return keys.insert(key).inserted
        }
        let retained = (entries + fresh).filter { $0.timestamp >= cutoff }
        // Rebuild the key set only when old entries were dropped.
        seenKeys = retained.count < entries.count + fresh.count
            ? Set(retained.compactMap(\.dedupKey))
            : keys
        entries = retained

        malformedLineCount += result.malformedLineCount
        let now = Date()
        lastScanAt = now
        snapshot = SnapshotBuilder.build(entries: entries, now: now)

        scanTask = nil
        if needsRescan {
            needsRescan = false
            refresh()
        }
    }
}

enum PlanUsageState: Equatable {
    case loading
    case loaded(PlanUsage, fetchedAt: Date)
    /// Keeps the last good value on screen while the error is shown.
    case failed(PlanUsageError, lastKnown: PlanUsage?)

    var usage: PlanUsage? {
        switch self {
        case .loading: nil
        case .loaded(let usage, _): usage
        case .failed(_, let lastKnown): lastKnown
        }
    }

    var error: PlanUsageError? {
        if case .failed(let error, _) = self { return error }
        return nil
    }
}
