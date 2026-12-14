import Foundation

/// Writing a folder into zoxide's history, so the `z` command in a shell learns it too. Behind a
/// protocol so tests can watch what's written without running anything.
public protocol ZoxideRecording: Sendable {
    /// Whether zoxide is installed and can be run from here.
    var isAvailable: Bool { get }
    /// Adds one folder to zoxide's history. Quiet: a failure just leaves the shell's history alone.
    func record(_ path: String)
}

/// Nothing to write to: the app keeps its own history and says nothing about zoxide.
public struct NoZoxide: ZoxideRecording {
    public init() {}
    public var isAvailable: Bool { false }
    public func record(_ path: String) {}
}
