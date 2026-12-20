# Матрица поддержки платформ / Platform Support Matrix

## Текущая платформа / Current Supported Platform

- **macOS:**
  - **Минимальная версия / Minimum OS:** macOS 13.0 Ventura
  - **Стек / Stack:** Swift 5.9+, SwiftUI, Xcode
  - **Архитектуры / Architectures:** Apple Silicon (M-series) и Intel (x86_64)
  - **Статус проверки / Verification Status:** Подтверждено локальной сборкой и тестами / Verified by local builds and test suites.
  - **Привилегии и сеть / Permissions & Network:** Минимальные привилегии, локальное хранение данных в Application Support, без фоновой телеметрии.

## Будущие платформы (Бэклог) / Future Platforms (Backlog)

- **Windows, Linux, Android, iOS, iPadOS:**
  - **Статус / Status:** Не проверено / В бэклоге (Unverified / Backlog).
  - **Ограничения / Limitations:** Поддержка не гарантируется. Реализация отложена до подтверждения стабильности и востребованности базового сценария на macOS. Для мобильных платформ (iOS, iPadOS, Android) потребуется отдельное проектирование адаптированного интерфейса (UX) под мобильные экраны.
