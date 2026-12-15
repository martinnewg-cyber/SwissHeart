import Foundation
import UIKit
import ImageIO

enum ExploitEngineType: String, CaseIterable, Identifiable {
    case escape = "Escape"
    case hotd0g = "hotd0g"

    var id: String { rawValue }

    var badgeText: String {
        switch self {
        case .escape:
            return "Только анимированные обои"
        case .hotd0g:
            return "Анимированные обои и тема пароля"
        }
    }
}

enum ModTarget: String, CaseIterable, Identifiable {
    case animatedWallpaper = "Анимированные обои"
    case passcodeTheme = "Тема экрана пароля"

    var id: String { rawValue }
}

enum AppLanguageOption: String, CaseIterable, Identifiable {
    case ru = "Русский"
    case en = "English"

    var id: String { rawValue }
}

struct DevicePreset: Identifiable, Equatable, Codable {
    let id: String
    let modelName: String
    let iosLabel: String
    let colorName: String
    let symbolName: String

    static let presets: [DevicePreset] = [
        DevicePreset(
            id: "iphone_13",
            modelName: "iPhone 13",
            iosLabel: "iOS 26.6.1",
            colorName: "Цвет не определён",
            symbolName: "iphone"
        ),
        DevicePreset(
            id: "iphone_duo",
            modelName: "iPhone Duo",
            iosLabel: "iOS 26.6.1",
            colorName: "Titanium Duo",
            symbolName: "iphone.gen3"
        ),
        DevicePreset(
            id: "iphone_16_pro",
            modelName: "iPhone 16 Pro",
            iosLabel: "iOS 26.6.1",
            colorName: "Desert Titanium",
            symbolName: "iphone.gen2"
        )
    ]
}

@MainActor
final class SwissHeartViewModel: ObservableObject {
    private let defaults = UserDefaults.standard

    private enum Keys {
        static let exploit = "sh.exploit"
        static let presetID = "sh.devicePresetID"
        static let customModelName = "sh.customModelName"
        static let customColorName = "sh.customColorName"
        static let customDeviceImageName = "sh.customDeviceImageName"
        static let language = "sh.language"
        static let target = "sh.target"
    }

    @Published var selectedExploit: ExploitEngineType {
        didSet { defaults.set(selectedExploit.rawValue, forKey: Keys.exploit) }
    }

    @Published var selectedTarget: ModTarget {
        didSet { defaults.set(selectedTarget.rawValue, forKey: Keys.target) }
    }

    @Published var language: AppLanguageOption {
        didSet { defaults.set(language.rawValue, forKey: Keys.language) }
    }

    @Published var devicePreset: DevicePreset {
        didSet { defaults.set(devicePreset.id, forKey: Keys.presetID) }
    }

    @Published var customModelName: String {
        didSet { defaults.set(customModelName, forKey: Keys.customModelName) }
    }

    @Published var customColorName: String {
        didSet { defaults.set(customColorName, forKey: Keys.customColorName) }
    }

    @Published var customDeviceImageURL: URL?
    @Published var lastAppliedFileName: String?
    @Published var statusMessage: String = "Выберите файл — применение запустится сразу"
    @Published var isBusy: Bool = false

    var effectiveModelTitle: String {
        let trimmed = customModelName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? devicePreset.modelName : trimmed
    }

    var effectiveColorTitle: String {
        let trimmed = customColorName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? devicePreset.colorName : trimmed
    }

    init() {
        let savedExploit = defaults.string(forKey: Keys.exploit).flatMap(ExploitEngineType.init(rawValue:)) ?? .hotd0g
        let savedTarget = defaults.string(forKey: Keys.target).flatMap(ModTarget.init(rawValue:)) ?? .animatedWallpaper
        let savedLang = defaults.string(forKey: Keys.language).flatMap(AppLanguageOption.init(rawValue:)) ?? .ru
        let savedPresetID = defaults.string(forKey: Keys.presetID) ?? "iphone_13"
        let preset = DevicePreset.presets.first(where: { $0.id == savedPresetID }) ?? DevicePreset.presets[0]

        self.selectedExploit = savedExploit
        self.selectedTarget = (savedExploit == .escape && savedTarget == .passcodeTheme) ? .animatedWallpaper : savedTarget
        self.language = savedLang
        self.devicePreset = preset
        self.customModelName = defaults.string(forKey: Keys.customModelName) ?? preset.modelName
        self.customColorName = defaults.string(forKey: Keys.customColorName) ?? preset.colorName

        if let imgName = defaults.string(forKey: Keys.customDeviceImageName) {
            let candidate = Self.appSupportDirectory().appendingPathComponent(imgName)
            if FileManager.default.fileExists(atPath: candidate.path) {
                self.customDeviceImageURL = candidate
            }
        }
    }

    func switchExploit(to engine: ExploitEngineType) {
        selectedExploit = engine
        if engine == .escape && selectedTarget == .passcodeTheme {
            selectedTarget = .animatedWallpaper
            statusMessage = "Escape работает только с анимированными обоями."
        } else {
            statusMessage = "Активный движок: \(engine.rawValue)"
        }
    }

    func switchTarget(to target: ModTarget) {
        selectedTarget = target
        if target == .passcodeTheme && selectedExploit == .escape {
            selectedExploit = .hotd0g
            statusMessage = "Для темы пароля выбран движок hotd0g."
        }
    }

    func selectPreset(_ preset: DevicePreset) {
        devicePreset = preset
        customModelName = preset.modelName
        customColorName = preset.colorName
        statusMessage = "Модель изменена на \(preset.modelName)"
    }

    func cycleLanguage() {
        let all = AppLanguageOption.allCases
        guard let idx = all.firstIndex(of: language) else { return }
        language = all[(idx + 1) % all.count]
        statusMessage = "Язык: \(language.rawValue)"
    }

    func saveCustomDeviceImage(from sourceURL: URL) {
        Task {
            do {
                let savedURL = try copyIntoAppSupport(sourceURL: sourceURL, prefix: "DeviceIcon")
                guard UIImage(contentsOfFile: savedURL.path) != nil else {
                    throw NSError(domain: "SwissHeart", code: 11, userInfo: [NSLocalizedDescriptionKey: "Некорректная картинка модели"])
                }
                self.customDeviceImageURL = savedURL
                self.defaults.set(savedURL.lastPathComponent, forKey: Keys.customDeviceImageName)
                self.statusMessage = "Картинка модели обновлена"
            } catch {
                self.statusMessage = "Ошибка картинки модели: \(error.localizedDescription)"
            }
        }
    }

    /// Сразу запускает применение выбранного файла без кнопки «Запустить»
    func pickAndRunImmediately(url: URL) {
        if selectedTarget == .passcodeTheme && selectedExploit == .escape {
            selectedExploit = .hotd0g
        }

        isBusy = true
        statusMessage = "Запуск (\(selectedExploit.rawValue)) для \(url.lastPathComponent)..."

        Task {
            do {
                let localFile = try copyIntoAppSupport(sourceURL: url, prefix: "Payload")
                lastAppliedFileName = url.lastPathComponent

                switch (selectedExploit, selectedTarget) {
                case (.escape, .animatedWallpaper):
                    try validateAnimatedImage(at: localFile)
                    try applyAnimatedWallpaperWithEscape(fileURL: localFile)
                    statusMessage = "Применены анимированные обои через Escape"

                case (.hotd0g, .animatedWallpaper):
                    try validateAnimatedImage(at: localFile)
                    try applyAnimatedWallpaperWithHotd0g(fileURL: localFile)
                    statusMessage = "Применены анимированные обои через hotd0g"

                case (.hotd0g, .passcodeTheme):
                    try applyPasscodeThemeWithHotd0g(fileURL: localFile)
                    statusMessage = "Применена тема пароля через hotd0g"

                case (.escape, .passcodeTheme):
                    statusMessage = "Escape не поддерживает тему пароля."
                }
            } catch {
                statusMessage = "Ошибка: \(error.localizedDescription)"
            }
            self.isBusy = false
        }
    }

    private func validateAnimatedImage(at url: URL) throws {
        guard UIImage(contentsOfFile: url.path) != nil else {
            throw NSError(domain: "SwissHeart", code: 21, userInfo: [NSLocalizedDescriptionKey: "Файл не является изображением"])
        }
        let source = CGImageSourceCreateWithURL(url as CFURL, nil)
        let frames = source.map { CGImageSourceGetCount($0) } ?? 0
        if frames <= 1 {
            throw NSError(domain: "SwissHeart", code: 22, userInfo: [NSLocalizedDescriptionKey: "Нужен анимированный файл обоев (>1 кадра)"])
        }
    }

    private static func appSupportDirectory() -> URL {
        let fm = FileManager.default
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("SwissHeart", isDirectory: true)
        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private func copyIntoAppSupport(sourceURL: URL, prefix: String) throws -> URL {
        let accessing = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if accessing { sourceURL.stopAccessingSecurityScopedResource() }
        }

        let fm = FileManager.default
        let dir = Self.appSupportDirectory()
        let ext = sourceURL.pathExtension.isEmpty ? "bin" : sourceURL.pathExtension
        let targetName = "\(prefix)_\(UUID().uuidString).\(ext)"
        let destination = dir.appendingPathComponent(targetName)
        try fm.copyItem(at: sourceURL, to: destination)
        return destination
    }

    // MARK: - Escape (только анимированные обои)
    private func applyAnimatedWallpaperWithEscape(fileURL: URL) throws {
        // TODO: Вызов функции применения анимированных обоев из EscapeEngine.m / BQCore.m (fileURL.path)
    }

    // MARK: - hotd0g (анимированные обои и тема пароля)
    private func applyAnimatedWallpaperWithHotd0g(fileURL: URL) throws {
        // TODO: Вызов функции применения анимированных обоев из Hotd0gShim.m (fileURL.path)
    }

    private func applyPasscodeThemeWithHotd0g(fileURL: URL) throws {
        // TODO: Вызов функции применения темы экрана пароля из Hotd0gShim.m (fileURL.path)
    }
}
