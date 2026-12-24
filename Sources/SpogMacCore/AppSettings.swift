import Foundation

/// Top-level modules of the combined Spog Mac app.
public enum AppModule: String, Codable, CaseIterable {
    case planner
    case focus
    case notes
    case materials
    case work
    case displays

    /// Modules that are on in a fresh install.
    public static var defaultEnabled: [AppModule] {
        allCases
    }

    public func displayTitle(for language: AppLanguage) -> String {
        let strings = PlannerStrings(language: language)
        switch self {
        case .planner: return strings.modulePlanner
        case .focus: return strings.moduleFocus
        case .notes: return strings.moduleNotes
        case .materials: return strings.moduleMaterials
        case .work: return strings.moduleWork
        case .displays: return strings.moduleDisplays
        }
    }
}

/// User-configurable focus/break intervals. Values are not presented as scientifically optimal.
public struct FocusSettings: Codable, Equatable {
    public var workMinutes: Int
    public var breakMinutes: Int
    public var longBreakMinutes: Int
    public var cyclesBeforeLongBreak: Int

    public init(
        workMinutes: Int = 25,
        breakMinutes: Int = 5,
        longBreakMinutes: Int = 15,
        cyclesBeforeLongBreak: Int = 4
    ) {
        self.workMinutes = workMinutes
        self.breakMinutes = breakMinutes
        self.longBreakMinutes = longBreakMinutes
        self.cyclesBeforeLongBreak = cyclesBeforeLongBreak
    }

    /// Keeps values in a sane, usable range for the timer UI.
    public func clamped() -> FocusSettings {
        FocusSettings(
            workMinutes: min(max(workMinutes, 1), 180),
            breakMinutes: min(max(breakMinutes, 1), 60),
            longBreakMinutes: min(max(longBreakMinutes, 1), 120),
            cyclesBeforeLongBreak: min(max(cyclesBeforeLongBreak, 2), 8)
        )
    }

    private enum CodingKeys: String, CodingKey {
        case workMinutes, breakMinutes, longBreakMinutes, cyclesBeforeLongBreak
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            workMinutes: try container.decodeIfPresent(Int.self, forKey: .workMinutes) ?? 25,
            breakMinutes: try container.decodeIfPresent(Int.self, forKey: .breakMinutes) ?? 5,
            longBreakMinutes: try container.decodeIfPresent(Int.self, forKey: .longBreakMinutes) ?? 15,
            cyclesBeforeLongBreak: try container.decodeIfPresent(Int.self, forKey: .cyclesBeforeLongBreak) ?? 4
        )
    }
}

/// Appearance mode for the app window.
public enum AppearanceMode: String, Codable, CaseIterable {
    case system
    case light
    case dark

    public func displayTitle(for language: AppLanguage) -> String {
        let strings = PlannerStrings(language: language)
        switch self {
        case .system: return strings.appearanceSystem
        case .light: return strings.appearanceLight
        case .dark: return strings.appearanceDark
        }
    }
}

/// Accent color palette applied to controls and highlights.
public enum AccentPalette: String, Codable, CaseIterable {
    case blue
    case violet
    case pink
    case orange
    case green
    case graphite

    public func displayTitle(for language: AppLanguage) -> String {
        let strings = PlannerStrings(language: language)
        switch self {
        case .blue: return strings.paletteBlue
        case .violet: return strings.paletteViolet
        case .pink: return strings.palettePink
        case .orange: return strings.paletteOrange
        case .green: return strings.paletteGreen
        case .graphite: return strings.paletteGraphite
        }
    }
}

/// App-wide settings: which modules are enabled, focus intervals, and appearance.
public struct AppSettings: Codable, Equatable {
    public var enabledModules: [AppModule]
    public var focus: FocusSettings
    public var appearance: AppearanceMode
    public var accentPalette: AccentPalette
    public var shortcuts: ShortcutSettings
    public var breakReminder: BreakReminderSettings
    /// Random-interval warm-up reminders.
    public var warmUp: WarmUpSettings
    public var layout: LayoutSettings
    /// Order and visibility of the Home dashboard panels.
    public var home: HomeLayoutSettings
    /// Explicit interface language; nil follows the system locale.
    public var language: AppLanguage?
    /// Camera mirror preferences (camera starts only on a click).
    public var mirror: MirrorSettings
    /// Notch-style quick panel preferences and triggers.
    public var notch: NotchSettings

    public init(
        enabledModules: [AppModule] = AppModule.defaultEnabled,
        focus: FocusSettings = FocusSettings(),
        appearance: AppearanceMode = .system,
        accentPalette: AccentPalette = .blue,
        shortcuts: ShortcutSettings = ShortcutSettings(),
        breakReminder: BreakReminderSettings = BreakReminderSettings(),
        warmUp: WarmUpSettings = WarmUpSettings(),
        layout: LayoutSettings = LayoutSettings(),
        home: HomeLayoutSettings = HomeLayoutSettings(),
        language: AppLanguage? = nil,
        mirror: MirrorSettings = MirrorSettings(),
        notch: NotchSettings = NotchSettings()
    ) {
        self.enabledModules = Self.unique(enabledModules)
        self.focus = focus.clamped()
        self.appearance = appearance
        self.accentPalette = accentPalette
        self.shortcuts = shortcuts
        self.breakReminder = breakReminder.clamped()
        self.warmUp = warmUp.clamped()
        self.layout = layout.clamped()
        self.home = home
        self.language = language
        self.mirror = mirror
        self.notch = notch
    }

    public func isEnabled(_ module: AppModule) -> Bool {
        enabledModules.contains(module)
    }

    public mutating func setModule(_ module: AppModule, enabled: Bool) {
        if enabled {
            if !enabledModules.contains(module) {
                enabledModules.append(module)
            }
            enabledModules = AppModule.allCases.filter { enabledModules.contains($0) }
        } else {
            enabledModules.removeAll { $0 == module }
        }
    }

    private static func unique(_ modules: [AppModule]) -> [AppModule] {
        AppModule.allCases.filter { modules.contains($0) }
    }

    private enum CodingKeys: String, CodingKey {
        case enabledModules, focus, appearance, accentPalette, shortcuts, breakReminder, warmUp, layout, home, language, mirror, notch
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let modules = try container.decodeIfPresent([AppModule].self, forKey: .enabledModules) ?? AppModule.defaultEnabled
        let focus = try container.decodeIfPresent(FocusSettings.self, forKey: .focus) ?? FocusSettings()
        let appearance = try container.decodeIfPresent(AppearanceMode.self, forKey: .appearance) ?? .system
        let palette = try container.decodeIfPresent(AccentPalette.self, forKey: .accentPalette) ?? .blue
        let shortcuts = try container.decodeIfPresent(ShortcutSettings.self, forKey: .shortcuts) ?? ShortcutSettings()
        let breakReminder = try container.decodeIfPresent(BreakReminderSettings.self, forKey: .breakReminder) ?? BreakReminderSettings()
        let warmUp = try container.decodeIfPresent(WarmUpSettings.self, forKey: .warmUp) ?? WarmUpSettings()
        let layout = try container.decodeIfPresent(LayoutSettings.self, forKey: .layout) ?? LayoutSettings()
        let home = try container.decodeIfPresent(HomeLayoutSettings.self, forKey: .home) ?? HomeLayoutSettings()
        let language = try container.decodeIfPresent(AppLanguage.self, forKey: .language)
        let mirror = try container.decodeIfPresent(MirrorSettings.self, forKey: .mirror) ?? MirrorSettings()
        let notch = try container.decodeIfPresent(NotchSettings.self, forKey: .notch) ?? NotchSettings()
        self.init(
            enabledModules: modules,
            focus: focus,
            appearance: appearance,
            accentPalette: palette,
            shortcuts: shortcuts,
            breakReminder: breakReminder,
            warmUp: warmUp,
            layout: layout,
            home: home,
            language: language,
            mirror: mirror,
            notch: notch
        )
    }
}

public enum AppSettingsStore {
    public static func load(from url: URL) -> AppSettings {
        guard let data = try? Data(contentsOf: url) else {
            return AppSettings()
        }
        do {
            return try JSONDecoder().decode(AppSettings.self, from: data)
        } catch {
            return AppSettings()
        }
    }

    public static func save(_ settings: AppSettings, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(settings)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}
