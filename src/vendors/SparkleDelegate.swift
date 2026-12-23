import Cocoa
import Sparkle

class SparkleDelegate: NSObject, SPUUpdaterDelegate {
    /// Outcome of a Sparkle update check from the app's point of view. We collapse "no update
    /// found" and "check failed" into `.upToDate` because every caller wants the same
    /// fallthrough behavior in both cases.
    enum UpdateCheckResult {
        case updateAvailable(SUAppcastItem)
        case upToDate
    }

    /// Session-scoped cache of the most recent update-check outcome. `nil` until the first
    /// check (any kind — feedback preflight, manual Preferences click, scheduled background)
    /// completes. Memory-only by design: a fresh app launch should re-check once.
    /// Always written through the Sparkle delegate callbacks below, so even a check we
    /// initiated for one purpose populates the cache for any later caller.
    var cachedResult: UpdateCheckResult?

    /// One-shot completion handler used by callers that want to drive UI (e.g. the feedback
    /// window's spinner). Cleared as soon as it fires, so each request gets exactly one
    /// callback. The cache update is independent of this listener — even if no one's
    /// subscribed, the result still lands in `cachedResult`.
    var onNextCheckCompletion: ((UpdateCheckResult) -> Void)?

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        store(.updateAvailable(item))
    }

    func updaterDidNotFindUpdate(_ updater: SPUUpdater) {
        store(.upToDate)
    }

    private func store(_ result: UpdateCheckResult) {
        cachedResult = result
        let cb = onNextCheckCompletion
        onNextCheckCompletion = nil
        cb?(result)
    }
}

/// Sparkle's updater, reading this repository's releases (`SUFeedURL`). One click on "Install Update" does the rest.
final class UpdaterController {
    let updater: SPUUpdater
    private var isStarted = false

    init(_ delegate: SparkleDelegate) {
        updater = SPUUpdater(hostBundle: .main, applicationBundle: .main,
            userDriver: OneClickUserDriver(hostBundle: .main, delegate: nil), delegate: delegate)
    }

    func startUpdater() {
        guard !isStarted else { return }
        do {
            try updater.start()
            isStarted = true
        } catch {
            Logger.error { "\(error)" }
        }
    }

    func checkForUpdates(_ sender: Any?) { updater.checkForUpdates() }
}

final class OneClickUserDriver: SPUStandardUserDriver {
    /// The user already asked for it: no second question once the download is there.
    override func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) {
        reply(.install)
    }

    /// Without a Dock icon, Sparkle leaves the news behind the other windows. Bring it up, without taking the keyboard.
    override func showUpdateFound(with appcastItem: SUAppcastItem, state: SPUUserUpdateState, reply: @escaping (SPUUserUpdateChoice) -> Void) {
        super.showUpdateFound(with: appcastItem, state: state, reply: reply)
        guard !state.userInitiated else { return }
        NSApp.windows.first { $0.windowController.map { NSStringFromClass(type(of: $0)) } == "SUUpdateAlert" }?.orderFrontRegardless()
    }
}
