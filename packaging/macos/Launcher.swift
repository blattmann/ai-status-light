import AppKit

let app = NSApplication.shared
let terminal = Process()
terminal.executableURL = URL(fileURLWithPath: "/usr/bin/open")

if let setup = Bundle.main.url(forResource: "Setup AI Status Light", withExtension: "command") {
    terminal.arguments = ["-a", "Terminal", setup.path]
    do {
        try terminal.run()
        terminal.waitUntilExit()
        if terminal.terminationStatus == 0 {
            exit(EXIT_SUCCESS)
        }
    } catch {
        fputs("\(error)\n", stderr)
    }
}

app.setActivationPolicy(.regular)
app.activate(ignoringOtherApps: true)
let alert = NSAlert()
alert.messageText = "Couldn’t open AI Status Light Setup"
alert.informativeText = "Open the disk image in Finder and try again."
alert.alertStyle = .critical
alert.runModal()
exit(EXIT_FAILURE)
