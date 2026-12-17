import AppKit

@MainActor
private func runApp() {
    let application = NSApplication.shared
    let coordinator = AppCoordinator()
    application.delegate = coordinator
    application.run()
}

MainActor.assumeIsolated {
    runApp()
}
