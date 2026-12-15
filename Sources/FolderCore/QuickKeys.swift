import CoreGraphics
import Foundation

/// The nine keys ⌃A ⌃S ⌃D ⌃F ⌃G ⌃H ⌃J ⌃K ⌃L: one for each of the first nine folders the panel lists,
/// in the order they're shown, so a folder can be picked without reaching for the mouse. The letters
/// are the home row, left to right, which is where the fingers already are.
public enum QuickKeys {
    /// The home row, left to right.
    public static let letters: [Character] = ["a", "s", "d", "f", "g", "h", "j", "k", "l"]

    /// How many folders the keys cover.
    public static var count: Int { letters.count }

    /// The key for the folder at `index`, 0 being the first; nil past the ninth.
    public static func letter(at index: Int) -> Character? {
        letters.indices.contains(index) ? letters[index] : nil
    }

    /// Which key picks each path, given the paths in the order they're listed. Only the first nine
    /// get one.
    public static func assign(to paths: [String]) -> [String: Character] {
        var keys: [String: Character] = [:]
        for (index, path) in paths.prefix(count).enumerated() {
            guard let letter = letter(at: index) else { continue }
            keys[path] = letter
        }
        return keys
    }

    /// The paths whose rows are on screen, given the list's rows top to bottom and where each is
    /// drawn in the list's scrolling coordinates. A list longer than the panel scrolls, and the
    /// keys must stand for what's on screen, so scrolling changes which folders they pick — and
    /// picking one never scrolls the list itself.
    public static func onScreen(_ paths: [String], frames: [String: CGRect], viewport: CGRect) -> [String] {
        paths.filter { path in
            guard let frame = frames[path] else { return false }
            return frame.intersects(viewport)
        }
    }

    /// The key that types `typed`, if it's one of the nine. Case doesn't matter, so a shifted key
    /// still counts.
    public static func letter(typed: String?) -> Character? {
        guard let typed, typed.count == 1, let first = typed.lowercased().first else { return nil }
        return letters.contains(first) ? first : nil
    }

    /// How the key is written in the panel, like "⌃A".
    public static func label(_ letter: Character) -> String {
        "⌃" + String(letter).uppercased()
    }
}
