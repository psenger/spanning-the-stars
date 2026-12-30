import AppKit
import Foundation
import Observation
import Sparkle

extension AvailableUpdate {
    init(from item: SUAppcastItem) {
        self.init(
            version: item.displayVersionString,
            notes: item.itemDescription ?? "",
            format: NotesFormat(sparkleFormat: item.itemDescriptionFormat),
            releaseURL: Self.releaseURL(
                info: item.infoURL,
                fullReleaseNotes: item.fullReleaseNotesURL,
                releaseNotes: item.releaseNotesURL
            )
        )
    }
}

/// Coordinates Sparkle 2 updates behind an `@Observable` interface so SwiftUI views
/// never import Sparkle directly.
@MainActor
@Observable
final class SparkleUpdater: NSObject, SPUStandardUserDriverDelegate {
    var available: AvailableUpdate?
    var canCheckForUpdates = false

    var automaticallyChecksForUpdates = false {
        didSet {
            if updater.automaticallyChecksForUpdates != automaticallyChecksForUpdates {
                updater.automaticallyChecksForUpdates = automaticallyChecksForUpdates
                syncFromSparkle()
            }
        }
    }
    var automaticallyDownloadsUpdates = false {
        didSet {
            if updater.automaticallyDownloadsUpdates != automaticallyDownloadsUpdates {
                updater.automaticallyDownloadsUpdates = automaticallyDownloadsUpdates
                syncFromSparkle()
            }
        }
    }
    var allowsAutomaticUpdates = false
    var lastUpdateCheckDate: Date?
    private(set) var skippedVersionLabel: String?

    /// Optional guard before relaunch. Return `false` to defer installation until the next quit.
    @ObservationIgnored var confirmRelaunch: @MainActor (String?) -> Bool = { _ in true }

    @ObservationIgnored private var userDriver: BannerUserDriver!
    @ObservationIgnored private var sparkle: SPUUpdater!
    @ObservationIgnored private var observations: [NSKeyValueObservation] = []
    private let defaults = UserDefaults.standard

    private static var shouldStartUpdater: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil
            && Bundle.main.bundleURL.pathExtension == "app"
    }

    override init() {
        super.init()
        SkippedUpdate.dropReachedSkip(in: defaults, isNewer: Self.isNewerThanApp)

        userDriver = BannerUserDriver(hostBundle: .main, delegate: self)
        userDriver.confirmRelaunch = { [weak self] version in
            self?.confirmRelaunch(version) ?? true
        }
        userDriver.didSkip = { [weak self] item in
            guard let self else { return }
            SkippedUpdate.rememberDisplayVersion(
                item.displayVersionString,
                forBuild: item.versionString,
                in: self.defaults
            )
        }
        sparkle = SPUUpdater(
            hostBundle: .main,
            applicationBundle: .main,
            userDriver: userDriver,
            delegate: nil
        )
        if Self.shouldStartUpdater {
            do { try sparkle.start() } catch { NSLog("Sparkle failed to start: \(error)") }
        }
        syncFromSparkle()

        let sync: @Sendable (SPUUpdater) -> Void = { [weak self] _ in
            MainActor.assumeIsolated { self?.syncFromSparkle() }
        }
        observations = [
            sparkle.observe(\.canCheckForUpdates, options: [.new]) { u, _ in sync(u) },
            sparkle.observe(\.automaticallyChecksForUpdates, options: [.new]) { u, _ in sync(u) },
            sparkle.observe(\.automaticallyDownloadsUpdates, options: [.new]) { u, _ in sync(u) },
            sparkle.observe(\.allowsAutomaticUpdates, options: [.new]) { u, _ in sync(u) },
            sparkle.observe(\.lastUpdateCheckDate, options: [.new]) { u, _ in sync(u) },
        ]
    }

    private var updater: SPUUpdater { sparkle }

    private static func isNewerThanApp(_ build: String) -> Bool {
        guard let current = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String else {
            return true
        }
        return SUStandardVersionComparator().compareVersion(build, toVersion: current) == .orderedDescending
    }

    private func syncFromSparkle() {
        if canCheckForUpdates != updater.canCheckForUpdates { canCheckForUpdates = updater.canCheckForUpdates }
        if automaticallyChecksForUpdates != updater.automaticallyChecksForUpdates {
            automaticallyChecksForUpdates = updater.automaticallyChecksForUpdates
        }
        if automaticallyDownloadsUpdates != updater.automaticallyDownloadsUpdates {
            automaticallyDownloadsUpdates = updater.automaticallyDownloadsUpdates
        }
        if allowsAutomaticUpdates != updater.allowsAutomaticUpdates {
            allowsAutomaticUpdates = updater.allowsAutomaticUpdates
        }
        if lastUpdateCheckDate != updater.lastUpdateCheckDate { lastUpdateCheckDate = updater.lastUpdateCheckDate }
        refreshSkippedVersion()
    }

    func refreshSkippedVersion() {
        let label = SkippedUpdate.label(in: defaults)
        if skippedVersionLabel != label { skippedVersionLabel = label }
    }

    // MARK: - Commands

    func checkForUpdates() { updater.checkForUpdates() }

    func installAvailable() {
        available = nil
        updater.checkForUpdates()
    }

    func openReleaseNotes() {
        guard let update = available else { return }
        NSWorkspace.shared.open(update.releaseURL)
    }

    func skipAvailable() {
        available = nil
        userDriver.replyToPendingUpdate(.skip)
    }

    func dismissAvailable() {
        available = nil
        userDriver.replyToPendingUpdate(.dismiss)
    }

    func clearSkippedVersion() {
        SkippedUpdate.clear(in: defaults)
        refreshSkippedVersion()
    }

    // MARK: - SPUStandardUserDriverDelegate (gentle reminders)

    nonisolated var supportsGentleScheduledUpdateReminders: Bool { true }

    nonisolated func standardUserDriverShouldHandleShowingScheduledUpdate(
        _ update: SUAppcastItem,
        andInImmediateFocus immediateFocus: Bool
    ) -> Bool {
        false   // suppress Sparkle's alert; show our non-modal banner instead
    }

    nonisolated func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool,
        forUpdate update: SUAppcastItem,
        state: SPUUserUpdateState
    ) {
        MainActor.assumeIsolated {
            guard !handleShowingUpdate else { return }
            available = AvailableUpdate(from: update)
        }
    }

    nonisolated func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) {
        MainActor.assumeIsolated { available = nil }
    }

    nonisolated func standardUserDriverWillFinishUpdateSession() {
        MainActor.assumeIsolated {
            available = nil
            refreshSkippedVersion()
        }
    }
}

@MainActor
private final class BannerUserDriver: SPUStandardUserDriver {
    private final class Reply {
        private var reply: ((SPUUserUpdateChoice) -> Void)?
        init(_ reply: @escaping (SPUUserUpdateChoice) -> Void) { self.reply = reply }
        func callAsFunction(_ choice: SPUUserUpdateChoice) {
            guard let reply else { return }
            self.reply = nil
            reply(choice)
        }
        func cancel() { reply = nil }
        var isPending: Bool { reply != nil }
    }

    private var pendingReply: Reply?
    private var pendingAnswer: ((SPUUserUpdateChoice) -> Void)?
    private var readyReply: Reply?
    var confirmRelaunch: @MainActor (String?) -> Bool = { _ in true }
    var didSkip: @MainActor (SUAppcastItem) -> Void = { _ in }
    private var offeredVersion: String?

    override func showUpdateFound(
        with appcastItem: SUAppcastItem,
        state: SPUUserUpdateState,
        reply: @escaping (SPUUserUpdateChoice) -> Void
    ) {
        let once = Reply(reply)
        pendingReply = once
        offeredVersion = appcastItem.displayVersionString
        let relaunches = state.stage == .installing && !appcastItem.isInformationOnlyUpdate
        let answered: (SPUUserUpdateChoice) -> Void = { [weak self] choice in
            guard once.isPending else { return }
            once(self?.answer(choice, for: appcastItem, relaunches: relaunches) ?? choice)
        }
        pendingAnswer = answered
        super.showUpdateFound(with: appcastItem, state: state) { choice in answered(choice) }
    }

    override func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) {
        let once = Reply(reply)
        readyReply = once
        super.showReady { [weak self] choice in
            guard once.isPending else { return }
            guard let self else { return once(choice) }
            once(choice == .install && !self.confirmRelaunch(self.offeredVersion) ? .dismiss : choice)
        }
    }

    private func answer(
        _ choice: SPUUserUpdateChoice,
        for item: SUAppcastItem,
        relaunches: Bool
    ) -> SPUUserUpdateChoice {
        switch choice {
        case .skip:
            didSkip(item)
            return choice
        case .install where relaunches:
            return confirmRelaunch(item.displayVersionString) ? .install : .dismiss
        default:
            return choice
        }
    }

    override func dismissUpdateInstallation() {
        pendingReply?.cancel()
        readyReply?.cancel()
        pendingReply = nil
        pendingAnswer = nil
        readyReply = nil
        offeredVersion = nil
        super.dismissUpdateInstallation()
    }

    func replyToPendingUpdate(_ choice: SPUUserUpdateChoice) {
        guard let answer = pendingAnswer else { return }
        pendingAnswer = nil
        answer(choice)
    }
}
