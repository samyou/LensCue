import AppKit
MainActor.assumeIsolated {
    let application = NSApplication.shared
    application.setActivationPolicy(.regular)
    let controller = Prompter()
    application.delegate = controller
    withExtendedLifetime(controller) { application.run() }
}
