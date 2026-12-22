import Foundation

/// Actions that can be triggered from the menu bar or with a keyboard shortcut.
public enum AppCommand: String, Codable, CaseIterable {
    case openHome
    case openPlanner
    case openFocus
    case openNotes
    case openMaterials
    case openSettings
    case newTask
    case newNote
    case toggleFocus

    public func title(for language: AppLanguage) -> String {
        let strings = PlannerStrings(language: language)
        switch self {
        case .openHome: return strings.commandOpenHome
        case .openPlanner: return strings.commandOpenPlanner
        case .openFocus: return strings.commandOpenFocus
        case .openNotes: return strings.commandOpenNotes
        case .openMaterials: return strings.commandOpenMaterials
        case .openSettings: return strings.commandOpenSettings
        case .newTask: return strings.commandNewTask
        case .newNote: return strings.commandNewNote
        case .toggleFocus: return strings.commandToggleFocus
        }
    }

    public func details(for language: AppLanguage) -> String {
        let strings = PlannerStrings(language: language)
        switch self {
        case .openHome: return strings.commandOpenHomeDetails
        case .openPlanner: return strings.commandOpenPlannerDetails
        case .openFocus: return strings.commandOpenFocusDetails
        case .openNotes: return strings.commandOpenNotesDetails
        case .openMaterials: return strings.commandOpenMaterialsDetails
        case .openSettings: return strings.commandOpenSettingsDetails
        case .newTask: return strings.commandNewTaskDetails
        case .newNote: return strings.commandNewNoteDetails
        case .toggleFocus: return strings.commandToggleFocusDetails
        }
    }

    public var defaultShortcut: ShortcutBinding? {
        switch self {
        case .openHome: return ShortcutBinding(key: "1", modifiers: [.command])
        case .openPlanner: return ShortcutBinding(key: "2", modifiers: [.command])
        case .openFocus: return ShortcutBinding(key: "3", modifiers: [.command])
        case .openNotes: return ShortcutBinding(key: "4", modifiers: [.command])
        case .openMaterials: return ShortcutBinding(key: "5", modifiers: [.command])
        case .openSettings: return ShortcutBinding(key: ",", modifiers: [.command])
        case .newTask: return ShortcutBinding(key: "n", modifiers: [.command])
        case .newNote: return ShortcutBinding(key: "n", modifiers: [.command, .shift])
        case .toggleFocus: return ShortcutBinding(key: "f", modifiers: [.command, .shift])
        }
    }
}

public enum ShortcutModifier: String, Codable, CaseIterable {
    case control
    case option
    case shift
    case command

    public var symbol: String {
        switch self {
        case .control: return "⌃"
        case .option: return "⌥"
        case .shift: return "⇧"
        case .command: return "⌘"
        }
    }
}

/// A single key plus modifiers, stored as plain data so it can live in settings.
public struct ShortcutBinding: Codable, Equatable, Hashable {
    public var key: String
    public var modifiers: Set<ShortcutModifier>

    public init(key: String, modifiers: Set<ShortcutModifier>) {
        self.key = key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        self.modifiers = modifiers
    }

    /// False when the key or the modifier set is empty (the shortcut is off).
    public var isUsable: Bool {
        !key.isEmpty && !modifiers.isEmpty
    }

    /// Display order follows the macOS convention: ⌃⌥⇧⌘.
    public var display: String {
        guard isUsable else { return "" }
        let ordered = ShortcutModifier.allCases.filter { modifiers.contains($0) }
        let symbols = ordered.map(\.symbol).joined()
        return symbols + key.uppercased()
    }

    private enum CodingKeys: String, CodingKey {
        case key, modifiers
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let key = try container.decode(String.self, forKey: .key)
        let rawModifiers = try container.decode([String].self, forKey: .modifiers)
        let modifiers = Set(rawModifiers.compactMap(ShortcutModifier.init(rawValue:)))
        self.init(key: key, modifiers: modifiers)
    }
}

/// Per-command shortcut overrides stored in app settings.
public struct ShortcutSettings: Codable, Equatable {
    public private(set) var bindings: [String: ShortcutBinding]

    public init(bindings: [String: ShortcutBinding] = ShortcutSettings.defaultBindings) {
        self.bindings = bindings
    }

    public static var defaultBindings: [String: ShortcutBinding] {
        var result: [String: ShortcutBinding] = [:]
        for command in AppCommand.allCases {
            result[command.rawValue] = command.defaultShortcut
        }
        return result
    }

    public func binding(for command: AppCommand) -> ShortcutBinding? {
        guard let binding = bindings[command.rawValue], binding.isUsable else { return nil }
        return binding
    }

    /// Returns the command already using this combination, if any.
    public func command(using binding: ShortcutBinding, excluding command: AppCommand) -> AppCommand? {
        guard binding.isUsable else { return nil }
        return AppCommand.allCases.first { candidate in
            candidate != command && self.binding(for: candidate) == binding
        }
    }

    /// Passing nil removes the shortcut for the command.
    public mutating func set(_ binding: ShortcutBinding?, for command: AppCommand) {
        if let binding, binding.isUsable {
            bindings[command.rawValue] = binding
        } else {
            bindings.removeValue(forKey: command.rawValue)
        }
    }

    public mutating func resetToDefaults() {
        bindings = ShortcutSettings.defaultBindings
    }

    private enum CodingKeys: String, CodingKey {
        case bindings
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decoded = try container.decodeIfPresent([String: ShortcutBinding].self, forKey: .bindings) ?? [:]
        var merged: [String: ShortcutBinding] = [:]
        for command in AppCommand.allCases {
            if let binding = decoded[command.rawValue], binding.isUsable {
                merged[command.rawValue] = binding
            }
        }
        self.bindings = merged
    }
}
