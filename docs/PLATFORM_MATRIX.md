# Матрица поддержки платформ / Platform Support Matrix

**Проверено / Checked:** 2026-12-20

**Хост проверки / Verification host:** macOS 27.3 (26C62), arm64; Xcode 27.2 (27B52), Apple Swift 6.4.2; `Package.swift`: `swift-tools-version: 5.9`, `platforms: [.macOS(.v13)]`.

## Текущая платформа / Current platform

- **macOS**
  - **Объявленный минимум / Declared deployment target:** macOS 13.0 Ventura (`.macOS(.v13)` в `Package.swift`). Запуск на macOS 13 не проверялся. / Not runtime-tested on macOS 13.
  - **Стек / Stack:** Swift tools 5.9, SwiftUI + Foundation. Фактическая сборка проверена на Xcode 27.2 / Swift 6.4.2. / Build verified with Xcode 27.2 / Swift 6.4.2.
  - **Apple Silicon (arm64):** `swift build` и `swift test` (5 XCTest) успешно выполнены 2026-12-20 на этом Mac (macOS 27.3, arm64). / `swift build` and `swift test` (5 XCTest tests) passed on 2026-12-20 on this Mac.
  - **Intel (x86_64):** кросс-компиляция `swift build --triple x86_64-apple-macosx13.0` успешно завершена 2026-12-20 на этом Mac; запуск и тесты на реальном Intel Mac не проверялись. / Cross-compilation succeeded on 2026-12-20; runtime and tests on actual Intel hardware were not verified.
  - **Старые версии macOS / Older macOS:** запуск на macOS 13 Ventura и других версиях ниже 27.3 не проверялся; 13.0 — только объявленный deployment target. / Runtime on macOS 13 Ventura or other versions below 27.3 was not verified; 13.0 is only the declared deployment target.
  - **Сеть, приватность и разрешения / Network, privacy, and permissions:** в `Sources/` нет сетевого кода, фоновых служб и телеметрии; данные планера хранятся локально в Application Support (`planner.json`). В репозитории нет entitlements или `Info.plist` с App Sandbox; исполняемый файл SwiftPM не упакован в подписанное `.app`. / `Sources/` contains no network code, background services, or telemetry; planner data is stored locally in Application Support (`planner.json`). The repository has no entitlements or `Info.plist` enabling App Sandbox, and the SwiftPM executable is not packaged as a signed `.app`.
  - **Статус / Status:** сборка, тесты и кросс-компиляция проверены; запуск на Intel и старых macOS остаётся неподтверждённым. / Build, tests, and cross-compilation verified; running on Intel and older macOS remains unverified.

## Будущие платформы / Future platforms

- **Windows, Linux, Android, iOS, iPadOS:** не проверялись и не реализованы; в бэклоге / unverified, not implemented, backlog. Поддержка не гарантируется до отдельного проектирования, сборки и тестов; для телефонов и планшетов потребуется адаптированный интерфейс. / Support is not promised until separately designed, built, and tested; phones and tablets need an adapted interface.
