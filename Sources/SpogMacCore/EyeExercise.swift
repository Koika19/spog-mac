import Foundation

/// A short neutral eye-exercise step for the guided break. Not medical advice.
public struct EyeExercise: Identifiable, Equatable {
    public let id: String
    public let titleRU: String
    public let titleEN: String
    public let detailRU: String
    public let detailEN: String
    public let seconds: Int
    public let icon: String

    public init(
        id: String,
        titleRU: String,
        titleEN: String,
        detailRU: String,
        detailEN: String,
        seconds: Int,
        icon: String
    ) {
        self.id = id
        self.titleRU = titleRU
        self.titleEN = titleEN
        self.detailRU = detailRU
        self.detailEN = detailEN
        self.seconds = max(seconds, 1)
        self.icon = icon
    }

    public func title(for language: AppLanguage) -> String {
        language == .ru ? titleRU : titleEN
    }

    public func detail(for language: AppLanguage) -> String {
        language == .ru ? detailRU : detailEN
    }

    /// Short neutral routine; it makes no claims about improving vision.
    public static let all: [EyeExercise] = [
        EyeExercise(
            id: "distance",
            titleRU: "Взгляд вдаль",
            titleEN: "Look into the distance",
            detailRU: "Отведи взгляд от экрана и смотри на дальний объект. Мягко моргай, плечи расслабь.",
            detailEN: "Look away from the screen at something far away. Blink softly and relax your shoulders.",
            seconds: 20,
            icon: "binoculars.fill"
        ),
        EyeExercise(
            id: "blink",
            titleRU: "Мягкое моргание",
            titleEN: "Gentle blinking",
            detailRU: "Медленно закрывай глаза, задержи на секунду и плавно открывай. Не жмурься.",
            detailEN: "Slowly close your eyes, pause for a second, and open them smoothly. Don’t squeeze.",
            seconds: 15,
            icon: "eye.fill"
        ),
        EyeExercise(
            id: "leftRight",
            titleRU: "Влево — вправо",
            titleEN: "Left — right",
            detailRU: "Голова неподвижна. Переведи взгляд влево, задержись, затем вправо. Повтори 6 раз.",
            detailEN: "Keep your head still. Look left, pause, then look right. Repeat 6 times.",
            seconds: 20,
            icon: "arrow.left.and.right"
        ),
        EyeExercise(
            id: "upDown",
            titleRU: "Вверх — вниз",
            titleEN: "Up — down",
            detailRU: "Не поворачивай голову. Посмотри вверх, затем вниз, движения медленные. Повтори 6 раз.",
            detailEN: "Keep your head still. Look up, then down, slowly. Repeat 6 times.",
            seconds: 20,
            icon: "arrow.up.and.down"
        ),
        EyeExercise(
            id: "figureEight",
            titleRU: "Восьмёрка",
            titleEN: "Figure eight",
            detailRU: "Опиши взглядом плавную «∞», сначала в одну сторону, затем в другую. По 4 круга.",
            detailEN: "Trace a smooth sideways figure eight with your eyes, one way then the other. 4 loops each.",
            seconds: 20,
            icon: "infinity"
        ),
        EyeExercise(
            id: "nearFar",
            titleRU: "Близко — далеко",
            titleEN: "Near — far",
            detailRU: "Посмотри на палец в 30 см от лица, затем вдаль. Повтори 6 раз в спокойном темпе.",
            detailEN: "Focus on a finger about 30 cm away, then on something far away. Repeat 6 times calmly.",
            seconds: 20,
            icon: "arrow.up.left.and.arrow.down.right"
        ),
        EyeExercise(
            id: "palms",
            titleRU: "Тёплые ладони",
            titleEN: "Warm palms",
            detailRU: "Потри ладони друг о друга, прикрой ими закрытые глаза и просто спокойно подыши.",
            detailEN: "Rub your palms together, cover your closed eyes, and take a few calm breaths.",
            seconds: 20,
            icon: "hand.raised.fill"
        ),
    ]

    /// Neutral warm-up moves for the body that can accompany the eye break.
    public static let warmUpMoves: [EyeExercise] = [
        EyeExercise(
            id: "shoulders",
            titleRU: "Плечи",
            titleEN: "Shoulders",
            detailRU: "Подними плечи к ушам, задержи на вдохе и мягко опусти на выдохе. 5 раз.",
            detailEN: "Lift your shoulders to your ears, hold on the inhale, and drop them on the exhale. 5 times.",
            seconds: 20,
            icon: "figure.arms.open"
        ),
        EyeExercise(
            id: "neck",
            titleRU: "Шея",
            titleEN: "Neck",
            detailRU: "Медленно поверни голову влево и вправо, не запрокидывая её. По 3 раза в каждую сторону.",
            detailEN: "Slowly turn your head left and right without tilting it back. 3 times each side.",
            seconds: 20,
            icon: "figure.walk"
        ),
        EyeExercise(
            id: "stretch",
            titleRU: "Потянуться",
            titleEN: "Stand and stretch",
            detailRU: "Встань, подними руки вверх и потянись. Сделай пару спокойных вдохов и выдохов.",
            detailEN: "Stand up, reach your arms overhead, and stretch. Take a couple of calm breaths.",
            seconds: 20,
            icon: "figure.cooldown"
        ),
        EyeExercise(
            id: "back",
            titleRU: "Спина и бока",
            titleEN: "Back and sides",
            detailRU: "Мягко наклонись влево и вправо, затем сделай лёгкий поворот корпуса. Без рывков.",
            detailEN: "Lean gently left and right, then add a light torso twist. No jerks.",
            seconds: 20,
            icon: "figure.flexibility"
        ),
    ]
}
