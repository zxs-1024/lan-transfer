import AppKit
import LANTransferCore

@main
enum LANTransferMain {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        let dockMode = DockVisibilityMode.fromStoredRawValue(
            UserDefaults.standard.string(forKey: "dockVisibilityMode")
        )
        app.setActivationPolicy(dockMode == .dockAndMenuBar ? .regular : .accessory)
        app.run()
    }
}
