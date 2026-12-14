import Foundation
import FolderCore

/// zoxide, if it's installed: every folder a dialog is sent to is added to the shell's own history,
/// so `z` in a terminal knows the folders you've been opening files in.
///
/// A menu bar app doesn't inherit a login shell's `PATH`, so the usual install places are looked in
/// directly rather than asking `which`. The write happens off the main thread: `zoxide add` is
/// quick, but a hung process must never freeze the panel.
struct LiveZoxide: ZoxideRecording {
    /// Where the package managers put it, most likely first.
    static let candidates = [
        "/opt/homebrew/bin/zoxide",          // Homebrew on Apple silicon
        "/usr/local/bin/zoxide",             // Homebrew on Intel
        NSHomeDirectory() + "/.cargo/bin/zoxide", // cargo install
        "/opt/local/bin/zoxide",             // MacPorts
        "/run/current-system/sw/bin/zoxide", // nix-darwin
    ]

    let executable: String?

    init() {
        executable = Self.candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    var isAvailable: Bool { executable != nil }

    func record(_ path: String) {
        guard let executable else { return }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = ["add", path]
        // Off the main thread: `zoxide add` is quick, but a hung process must never freeze the panel.
        DispatchQueue.global(qos: .utility).async {
            do {
                try process.run()
                process.waitUntilExit()
            } catch {
                // The shell's history simply doesn't learn this folder; the app's own still does.
            }
        }
    }
}
