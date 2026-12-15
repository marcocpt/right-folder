import Foundation

/// A quick key that was pressed: which folder it stands for, and whether the folder should also be
/// chosen once the dialog is there.
public struct QuickPress: Equatable, Sendable {
    public var letter: Character
    /// False when ⌘ was held as well: go to the folder and stop there, leaving the dialog's own
    /// Return to choose it.
    public var completes: Bool

    public init(letter: Character, completes: Bool) {
        self.letter = letter
        self.completes = completes
    }
}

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

    /// Reads a quick key from what was typed and which modifiers were held. Control is what makes
    /// it a quick key; Command held with it means "go there, don't choose"; Option isn't part of it.
    public static func press(typed: String?, control: Bool, command: Bool, option: Bool) -> QuickPress? {
        guard control, !option, let letter = letter(typed: typed) else { return nil }
        return QuickPress(letter: letter, completes: !command)
    }
}
