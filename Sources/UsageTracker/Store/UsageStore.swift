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
    /// A manual refresh may call the endpoint at most this often.
    private static let manualRefreshGap: TimeInterval = 30
    /// Tick-driven fetches tolerate a little timer drift.
    private static let tickGapTolerance = 0.9
    nonisolated private static let candidateRoots = [".claude/projects", ".config/claude/projects"]

    private(set) var snapshot: UsageSnapshot?
    private(set) var lastScanAt: Date?
    private(set) var malformedLineCount = 0
    private(set) var planUsage: PlanUsageState
    /// When the next official-usage call is allowed after a rate limit.
    private(set) var planRetryAt: Date?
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
    @ObservationIgnored private var pollState: PlanPollState
    @ObservationIgnored private let planCache = PlanUsageCache()

    init(roots: [URL] = UsageStore.existingDefaultRoots()) {
        self.roots = roots
        self.scanner = LogScanner(roots: roots)
        self.pollState = planCache.loadPollState()
        let cached = planCache.loadUsage()
        if let backoffUntil = pollState.backoffUntil, backoffUntil > Date() {
            // Still waiting out a rate limit from a previous run: say so instead of "loading".
            planUsage = .failed(.rateLimited(retryAfter: nil), last: cached)
        } else if let cached {
            planUsage = .loaded(cached.usage, fetchedAt: cached.fetchedAt)
        } else {
            planUsage = .loading
        }
        planRetryAt = pollState.backoffUntil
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
                self?.refreshAll(isManual: false)
                do {
                    try await Task.sleep(for: interval)
                } catch {
                    return
                }
            }
        }
    }

    func refreshAll(isManual: Bool) {
        refresh()
        let gap = isManual
            ? Self.manualRefreshGap
            : TimeInterval(refreshInterval.rawValue) * Self.tickGapTolerance
        refreshPlanUsage(minimumGap: gap)
    }

    private func refreshPlanUsage(minimumGap: TimeInterval) {
        guard planTask == nil else { return }
        let now = Date()
        guard pollState.canFetch(now: now, minimumGap: minimumGap) else { return }
        pollState.recordAttempt(at: now)
        planCache.savePollState(pollState)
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
        let now = Date()
        switch result {
        case .success(let usage):
            pollState.recordSuccess()
            planUsage = .loaded(usage, fetchedAt: now)
            planCache.saveUsage(usage, fetchedAt: now)
        case .failure(let error):
            if case .rateLimited(let retryAfter) = error {
                pollState.recordRateLimit(at: now, retryAfter: retryAfter)
            }
            planUsage = .failed(error, last: planUsage.lastKnown)
        }
        planRetryAt = pollState.backoffUntil
        planCache.savePollState(pollState)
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

struct FetchedPlanUsage: Equatable {
    let usage: PlanUsage
    let fetchedAt: Date
}

enum PlanUsageState: Equatable {
    case loading
    case loaded(PlanUsage, fetchedAt: Date)
    /// Keeps the last good value on screen while the error is shown.
    case failed(PlanUsageError, last: FetchedPlanUsage?)

    var lastKnown: FetchedPlanUsage? {
        switch self {
        case .loading: nil
        case .loaded(let usage, let fetchedAt): FetchedPlanUsage(usage: usage, fetchedAt: fetchedAt)
        case .failed(_, let last): last
        }
    }

    var usage: PlanUsage? { lastKnown?.usage }

    var error: PlanUsageError? {
        if case .failed(let error, _) = self { return error }
        return nil
    }
}
