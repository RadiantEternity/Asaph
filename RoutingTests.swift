// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI

// Read-only inventory. Never call route, startTV or tvSend from this test.
@main struct RoutingTests {
    @MainActor static func main() async {
        _=NSApplication.shared
        let preset=LaunchOutputs.booth
        for spec in preset.screens {
            let matches=NSScreen.screens.filter{spec.matches($0) && !$0.isMirrored && $0 != NSScreen.screens.first}
            print("Eligible",spec.name,"displays:",matches.count,"feed:",spec.feed.displayName)
        }
        let (ready,devices)=await Task.detached {
            defer{tvForget()}
            return VideoPort.scan(1)
        }.value
        print("Driver ready:",ready)
        for port in devices {
            print(port.model,"ID available:",port.hardwareID != 0,"30 Hz:",port.rates.contains(3000),"busy:",port.busy)
        }
        print("Available match:",preset.video?.match(devices)?.name ?? "none")
    }
}
