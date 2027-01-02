// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import Sparkle

@MainActor final class Updates: NSObject, ObservableObject, SPUUpdaterDelegate {
    static let shared = Updates()
    @Published private(set) var available = false
    @Published private(set) var reviewing = false
    @Published private(set) var ready = false
    private var controller: SPUStandardUpdaterController?
    private weak var booth: Booth?
    private var nextProbe = Date.distantPast

    func start(_ booth: Booth) {
        self.booth = booth
        guard controller == nil, Bundle.main.bundleIdentifier == "org.radianteternity.asaph" else { return }
        let driver = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: nil)
        controller = driver
        do {
            try driver.updater.start()
            ready = true
        } catch {
            NSLog("Asaph updater unavailable: %@", error.localizedDescription)
        }
    }

    // Information-only probes never display a dialog or download a new app.
    func probe() {
        guard ready, !reviewing, Date() >= nextProbe, booth?.updateSafe == true,
              let engine = controller?.updater, engine.canCheckForUpdates else { return }
        nextProbe = Date().addingTimeInterval(86400)
        engine.checkForUpdateInformation()
    }

    func check() {
        guard ready, !reviewing, booth?.updateSafe == true,
              let controller, controller.updater.canCheckForUpdates else { return }
        reviewing = true
        controller.checkForUpdates(nil)
    }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        available = true
    }
    func updaterDidNotFindUpdate(_ updater: SPUUpdater, error: Error) {
        available = false
    }
    func updater(_ updater: SPUUpdater, userDidMake choice: SPUUserUpdateChoice,
                 forUpdate item: SUAppcastItem, state: SPUUserUpdateState) {
        if choice == .skip { available = false }
    }
    func updaterShouldRelaunchApplication(_ updater: SPUUpdater) -> Bool {
        booth?.updateSafe == true
    }
    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: Error?) {
        reviewing = false
    }
}

struct UpdateNotice: View {
    @ObservedObject var b: Booth
    @ObservedObject private var updates = Updates.shared
    var body: some View {
        if updates.available && b.updateSafe && !updates.reviewing {
            Button("Update available…") { updates.check() }.foregroundStyle(mint)
        }
    }
}
