import AppKit

/// Letter shortcuts are configurable. Navigation, menu modifiers and Space stay reserved.
nonisolated struct KeyBindings: Codable, Equatable {
  enum Command: String, CaseIterable, Codable {
    case play = "k"
    case backward = "j"
    case forward = "l"
    case mute = "m"
    case captions = "c"
    case fullScreen = "f"
    case faster = "]"
    case slower = "["
    case normal = "="
    case nextChapter = "⇧⌘→"
    case previousChapter = "⇧⌘←"
    case loop = "⇧⌘l"

    var action: KeyAction {
      switch self {
      case .play: .togglePlayback
      case .backward: .skip(forward: false)
      case .forward: .skip(forward: true)
      case .mute: .toggleMute
      case .captions: .toggleSubtitles
      case .fullScreen: .toggleFullScreen
      case .faster: .faster
      case .slower: .slower
      case .normal: .normalSpeed
      case .nextChapter: .chapter(forward: true)
      case .previousChapter: .chapter(forward: false)
      case .loop: .markLoop
      }
    }
  }

  private var changes: [String: String] = [:]
  static let choices = "abcdefghijklmnopqrstuvwxyz".map { String($0) }

  subscript(_ command: Command) -> String { changes[command.rawValue] ?? command.rawValue }

  func help(_ action: String, _ command: Command) -> String {
    String(localized: .macActionKey(action, self[command].uppercased()))
  }

  static func menuHelp(_ action: LocalizedStringResource, _ key: String) -> String {
    String(localized: .macActionKey(String(localized: action), key))
  }

  static func shortcut(_ key: String, modifiers: NSEvent.ModifierFlags) -> String? {
    guard choices.contains(key.lowercased()), !modifiers.contains(.command),
      !modifiers.contains([.control, .option])
    else { return nil }
    var prefix = ""
    if modifiers.contains(.control) { prefix += "⌃" }
    if modifiers.contains(.option) { prefix += "⌥" }
    if modifiers.contains(.shift) { prefix += "⇧" }
    return prefix + key.lowercased()
  }

  func conflict(_ key: String, for command: Command) -> Command? {
    Command.allCases.first { $0 != command && self[$0] == key }
  }

  func available(_ key: String, for command: Command) -> Bool {
    guard let last = key.last, Self.choices.contains(String(last)),
      ["", "⌃", "⌥", "⇧", "⌃⇧", "⌥⇧"].contains(String(key.dropLast()))
    else { return false }
    return conflict(key, for: command) == nil
  }

  @discardableResult
  mutating func assign(_ letter: String, to command: Command) -> Bool {
    guard available(letter, for: command) else { return false }
    changes[command.rawValue] = letter == command.rawValue ? nil : letter
    return true
  }

  func action(_ key: String, modifiers: NSEvent.ModifierFlags) -> KeyAction? {
    if let key = Self.shortcut(key, modifiers: modifiers) {
      return Command.allCases.first { self[$0] == key }?.action
    }
    if let command = Command(rawValue: key), self[command] != key { return nil }
    return KeyAction(key: key, modifiers: modifiers)
  }
}
