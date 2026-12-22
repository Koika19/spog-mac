import Foundation

public enum SpogQuotes {
    public static let ru: [String] = [
        "Небольшой шаг сегодня — заметный результат к сессии.",
        "План на день снимает половину тревоги.",
        "Лучше двадцать минут каждый день, чем пять часов в последний момент.",
        "Записать дедлайн — значит перестать держать его в голове.",
        "Отдых — часть продуктивности, а не её противоположность.",
        "Сложная задача становится меньше, когда разбита на шаги.",
        "Сегодняшние маленькие дела — завтрашняя уверенность.",
        "Начать — уже половина дела.",
        "Порядок в задачах — порядок в голове.",
        "Хвали себя за сделанное, а не только за задуманное.",
    ]

    public static let en: [String] = [
        "A small step today is real progress by exam week.",
        "A clear daily plan removes half the worry.",
        "Twenty minutes a day beats a last-minute marathon.",
        "Writing a deadline down frees your mind from holding it.",
        "Rest is part of productivity, not its opposite.",
        "A big task shrinks once it is split into steps.",
        "Today's small wins become tomorrow's confidence.",
        "Starting is already half the work.",
        "Order in your tasks is order in your head.",
        "Appreciate what you finished, not only what you planned.",
    ]

    public static func quote(dayIndex: Int, language: AppLanguage) -> String {
        let quotes = language == .ru ? ru : en
        let index = dayIndex % quotes.count
        return quotes[index < 0 ? index + quotes.count : index]
    }

    public static func todayIndex(date: Date = Date(), calendar: Calendar = .current) -> Int {
        calendar.ordinality(of: .day, in: .year, for: date) ?? 1
    }
}
