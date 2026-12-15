import Foundation
import AppKit
@preconcurrency import UserNotifications
import Network

// MARK: - Background update checks
//
// Keeps ForgedBrew's available-update counts fresh while the app is running —
// crucially INCLUDING menu-bar-only / headless mode, where no window is on
// screen. This is the CleanMyMac-style "quietly check in the background"
// behavior: a lightweight repeating timer (NOT BGTaskScheduler, which is
// iOS/Catalyst-only) that, on each tick:
//
//   1. Runs a full inventory refresh via AppDataService.refreshEverything()
//      (Homebrew installed/outdated + Mac/other-app scan). Catalog fetches
//      already honor a 6-hour TTL, so the network footprint stays small.
//   2. Re-stamps the Dock + menu-bar badge with the new total.
//   3. If updates appeared that weren't there at the last check and the user
//      opted in, posts a native macOS notification so they find out even when
//      only the menu bar is showing.
//
// It also owns the launch refresh and keeps the badges in sync (see
// launchRefresh / observeUpdates), because both must work with no window.
//
// Interval and on/off come from StartupSettings (user-configurable in
// Settings ▸ Updates). The coordinator restarts its timer live when those
// change (StartupSettings.backgroundRefreshDidChange).
//
// Battery/Network friendly: skips a tick when offline (NWPathMonitor), and the
// underlying refreshEverything() already coalesces overlapping runs, so a manual
// rescan and a background tick can never double-run.
@MainActor
final class BackgroundRefreshCoordinator {
    static let shared = BackgroundRefreshCoordinator()

    private let settings = StartupSettings.shared

    // The AppDataService whose refreshEverything()/outdated counts we drive.
    // Set at launch by launchRefresh(appData:); the timer is a no-op until then.
    private weak var appData: AppDataService?

    // The running timer loop, if active. Cancelled on stop()/restart.
    private var loopTask: Task<Void, Never>?

    // The in-flight launch refresh, shared by the AppDelegate and the window.
    private var launchTask: Task<Void, Never>?

    // Network reachability. We skip a tick when there's no path so a check never
    // fails noisily offline; retryWhenOnline then runs it once the path returns.
    private let pathMonitor = NWPathMonitor()
    private var isOnline = true
    // A check failed or was skipped for lack of a network. Common right after a
    // restart: login items launch before Wi-Fi has joined.
    private var retryWhenOnline = false

    // The updates already accounted for, used to spot genuinely NEW ones for the
    // notification. nil = no baseline yet, so the first successful refresh only
    // records what's there. Compared by identity rather than by count, so
    // "installed one, another arrived" still notifies.
    private var knownUpdateIDs: Set<String>?
    private var isChecking = false

    // True once we've asked the system for notification authorization, so we only
    // prompt once per launch.
    private var didRequestNotificationAuth = false

    private init() {
        pathMonitor.pathUpdateHandler = { path in
            let online = (path.status == .satisfied)
            Task { @MainActor in BackgroundRefreshCoordinator.shared.pathChanged(online: online) }
        }
        pathMonitor.start(queue: DispatchQueue(label: "ai.perplexity.forgedbrew.netpath"))
    }

    private func pathChanged(online: Bool) {
        isOnline = online
        if online, retryWhenOnline {
            retryWhenOnline = false
            Task { await runCheck() }
        }
    }

    // MARK: - Launch

    // The launch refresh: loads everything, stamps the badges and starts the
    // periodic checks. Called from applicationDidFinishLaunching, NOT only from
    // the main window: a login launch with the menu bar on never shows a window,
    // so anything hung off the window's .task simply didn't run after a restart
    // and the menu bar sat at zero until the user opened the app.
    //
    // The window calls it too (awaiting the same run if it's still going), so
    // opening the window later still refreshes.
    func launchRefresh(appData: AppDataService) async {
        if self.appData == nil {
            self.appData = appData
            settings.backgroundRefreshDidChange = { [weak self] in self?.restart() }
            observeUpdates()
            start()
            Task { await refreshDockBadgePermission() }
        }
        if let launchTask {
            await launchTask.value
            return
        }
        let task = Task { @MainActor in
            defer { launchTask = nil }
            await appData.fetchBrewVersion()
            await appData.refreshEverything()
            settings.updateBadge(count: appData.availableUpdateCount)
            if appData.lastError == nil {
                // Pre-existing updates are the baseline; only later ones notify.
                knownUpdateIDs = appData.availableUpdateIDs
            } else if isOnline {
                // Online but failed: the network may have only just come up.
                Task {
                    try? await Task.sleep(for: .seconds(30))
                    await runCheck()
                }
            } else {
                retryWhenOnline = true
            }
        }
        launchTask = task
        await task.value
    }

    // Keeps the Dock + menu-bar badge in step with the data wherever it changes
    // (a scan, an update run from the popover, a park or an ignore), whether or
    // not a window exists. withObservationTracking fires once, so it re-arms.
    private func observeUpdates() {
        guard let appData else { return }
        withObservationTracking {
            _ = appData.availableUpdateIDs
        } onChange: {
            Task { @MainActor in
                let me = BackgroundRefreshCoordinator.shared
                me.updatesChanged()
                me.observeUpdates()
            }
        }
    }

    private func updatesChanged() {
        guard let appData else { return }
        settings.updateBadge(count: appData.availableUpdateCount)
        // Changes outside a background check come from the user acting in the app,
        // so they move the baseline instead of triggering a notification.
        if !isChecking, knownUpdateIDs != nil { knownUpdateIDs = appData.availableUpdateIDs }
    }

    // MARK: - Periodic checks

    // (Re)starts the repeating loop if the feature is enabled; otherwise stops.
    func start() {
        loopTask?.cancel()
        guard settings.backgroundRefreshEnabled else {
            loopTask = nil
            return
        }
        let hours = max(1, settings.backgroundRefreshHours)
        let intervalNanos = UInt64(hours) * 3_600 * 1_000_000_000
        loopTask = Task { [weak self] in
            // Don't immediately re-scan at launch — launchRefresh() already does
            // a full refresh. Wait one interval, then check on each subsequent
            // interval until cancelled.
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: intervalNanos)
                if Task.isCancelled { return }
                await self?.runCheck()
            }
        }
    }

    func stop() {
        loopTask?.cancel()
        loopTask = nil
    }

    private func restart() {
        start()
    }

    // One background check: refresh everything, restamp the badge, and notify
    // about new updates. No-ops gracefully if offline or unconfigured.
    private func runCheck() async {
        guard let appData, !isChecking else { return }
        guard isOnline else { retryWhenOnline = true; return }
        isChecking = true
        defer { isChecking = false }

        await appData.refreshEverything()

        let current = appData.availableUpdateIDs
        // Keep the Dock + menu-bar badge current even when no window is open.
        settings.updateBadge(count: appData.availableUpdateCount)

        let new = Self.newUpdates(known: knownUpdateIDs, current: current)
        if settings.notifyOnNewUpdates, !new.isEmpty {
            postNewUpdatesNotification(total: appData.availableUpdateCount, newlyAvailable: new.count)
        }
        // Don't let a failed first load become the baseline: the next good check
        // would announce every existing update as new.
        if knownUpdateIDs != nil || appData.lastError == nil { knownUpdateIDs = current }
    }

    // The updates in `current` that weren't already known. Empty when there is
    // no baseline yet.
    nonisolated static func newUpdates(known: Set<String>?, current: Set<String>) -> Set<String> {
        guard let known else { return [] }
        return current.subtracting(known)
    }

    // MARK: - Notification

    // macOS ties the Dock tile badge to notification permission: an app whose
    // notifications are off, or were approved without .badge, has its Dock count
    // hidden however often the app sets it.
    private static let notificationOptions: UNAuthorizationOptions = [.alert, .sound, .badge]

    // Works out whether macOS is hiding the Dock count, so Settings can say so.
    // Versions up to 2.4.9 asked without .badge, so for people who already
    // allow notifications this asks again to add it. Never asks anyone else:
    // nobody should be prompted at launch.
    func refreshDockBadgePermission() async {
        let center = UNUserNotificationCenter.current()
        var current = await center.notificationSettings()
        if current.authorizationStatus == .authorized, current.badgeSetting != .enabled {
            _ = try? await center.requestAuthorization(options: Self.notificationOptions)
            current = await center.notificationSettings()
        }
        switch current.authorizationStatus {
        case .denied: settings.isDockBadgeBlocked = true
        case .authorized: settings.isDockBadgeBlocked = current.badgeSetting != .enabled
        default: settings.isDockBadgeBlocked = false  // never asked: badges show.
        }
        settings.updateBadge(count: settings.lastUpdateCount)
    }

    private func postNewUpdatesNotification(total: Int, newlyAvailable: Int) {
        didRequestNotificationAuth = true
        Task {
            let center = UNUserNotificationCenter.current()
            let status = await center.notificationSettings().authorizationStatus

            var authorized = (status == .authorized || status == .provisional)
            if status == .notDetermined {
                authorized = (try? await center.requestAuthorization(options: Self.notificationOptions)) ?? false
            }
            guard authorized else { return }  // denied → respect it; badge still updates.

            let content = UNMutableNotificationContent()
            content.title = newlyAvailable == 1 ? "A new update is available"
                                                : "New updates are available"
            let plural = total == 1 ? "update" : "updates"
            content.body = "ForgedBrew found \(total) \(plural) ready to install."
            content.sound = .default
            // nil trigger → deliver immediately.
            let request = UNNotificationRequest(
                identifier: "ai.perplexity.forgedbrew.new-updates",
                content: content,
                trigger: nil)
            try? await center.add(request)
        }
    }
}
