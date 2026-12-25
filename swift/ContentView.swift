import SwiftUI

// MARK: - Модели данных

enum TestType: String, CaseIterable, Identifiable, Codable {
    case base = "Базовый тест"
    case fan = "Фан тест"
    
    var id: String { rawValue }
    
    var shortTitle: String {
        switch self {
        case .base: return "Базовый"
        case .fan: return "Фан"
        }
    }
    
    var subtitle: String {
        switch self {
        case .base: return "Оригинальный тест"
        case .fan: return "Создан студентами для доп. подготовки"
        }
    }
}

enum FinishReason: String, Codable {
    case completed = "Завершён"
    case timeout = "Время вышло"
    case exitedEarly = "Завершён досрочно"
}

enum QuizTimeFormatter {
    static func formatCountdown(_ seconds: Int) -> String {
        let s = max(0, seconds)
        let h = s / 3600
        let m = (s % 3600) / 60
        let sec = s % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, sec)
        } else {
            return String(format: "%02d:%02d", m, sec)
        }
    }
    
    static func formatHuman(_ seconds: Int) -> String {
        let s = max(0, seconds)
        let h = s / 3600
        let m = (s % 3600) / 60
        let sec = s % 60
        var parts: [String] = []
        if h > 0 { parts.append("\(h) ч") }
        if m > 0 { parts.append("\(m) мин") }
        if sec > 0 || parts.isEmpty { parts.append("\(sec) сек") }
        return parts.joined(separator: " ")
    }
}

enum Subject: String, CaseIterable, Identifiable, Codable {
    case anatomy = "Анатомия"
    case chemistry = "Химия"
    case genetics = "Генетика"
    case history = "История"
    
    var id: String { rawValue }
    
    // Время на 1 вопрос в секундах (умножается на общее количество вопросов в тесте):
    // Анатомия: 2 мин (120 с), Химия: 3 мин 40 с (220 с),
    // Генетика: 2 мин (120 с), Коммуникативные навыки / История: 1 мин 40 с (100 с).
    var secondsPerQuestion: Int {
        switch self {
        case .anatomy: return 120
        case .chemistry: return 220
        case .genetics: return 120
        case .history: return 100
        }
    }
    
    var isAvailable: Bool {
        self == .anatomy
    }
    
    func isAvailable(for testType: TestType) -> Bool {
        switch (self, testType) {
        case (.anatomy, .base): return true
        case (.anatomy, .fan): return true
        default: return false
        }
    }
    
    func totalInfo(for testType: TestType) -> String {
        switch (self, testType) {
        case (.anatomy, .base): return "375 вопросов • тест по 100 (50+50) • 200 мин"
        case (.anatomy, .fan): return "306 вопросов • тест по 100 (50+50) • 200 мин"
        case (.chemistry, _): return "139 вопросов • скоро"
        case (.genetics, _): return "113 вопросов • скоро"
        case (.history, _): return "120 вопросов • скоро"
        }
    }
}

struct QuizOption: Identifiable, Codable, Hashable {
    let id: UUID
    let text: String
    let isCorrect: Bool
    
    init(id: UUID = UUID(), text: String, isCorrect: Bool) {
        self.id = id
        self.text = text
        self.isCorrect = isCorrect
    }
}

struct Question: Identifiable, Codable {
    let id: UUID
    let module: Int // 1 или 2
    let text: String
    let options: [QuizOption]
    
    init(id: UUID = UUID(), module: Int, text: String, options: [QuizOption]) {
        self.id = id
        self.module = module
        self.text = text
        self.options = options
    }
}

struct MistakeRecord: Identifiable, Codable {
    let id: UUID
    let questionNumber: Int
    let module: Int
    let questionText: String
    let options: [String]
    let selectedOptionText: String?
    let correctOptionText: String
    
    init(
        id: UUID = UUID(),
        questionNumber: Int,
        module: Int,
        questionText: String,
        options: [String],
        selectedOptionText: String?,
        correctOptionText: String
    ) {
        self.id = id
        self.questionNumber = questionNumber
        self.module = module
        self.questionText = questionText
        self.options = options
        self.selectedOptionText = selectedOptionText
        self.correctOptionText = correctOptionText
    }
}

struct ActiveAttempt: Codable {
    let userName: String
    let subject: Subject
    let testType: TestType
    let startedAt: Date
    let totalDurationSeconds: Int
    let questions: [Question] // ровно 100: [0..<50] модуль 1, [50..<100] модуль 2
    var selectedAnswers: [UUID: UUID] // [questionID: selectedOptionID]
    
    init(
        userName: String,
        subject: Subject,
        testType: TestType,
        startedAt: Date,
        totalDurationSeconds: Int,
        questions: [Question],
        selectedAnswers: [UUID: UUID]
    ) {
        self.userName = userName
        self.subject = subject
        self.testType = testType
        self.startedAt = startedAt
        self.totalDurationSeconds = totalDurationSeconds
        self.questions = questions
        self.selectedAnswers = selectedAnswers
    }
    
    enum CodingKeys: String, CodingKey {
        case userName, subject, testType, startedAt, totalDurationSeconds, questions, selectedAnswers
    }
    
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        userName = try c.decode(String.self, forKey: .userName)
        subject = try c.decode(Subject.self, forKey: .subject)
        testType = try c.decodeIfPresent(TestType.self, forKey: .testType) ?? .base
        startedAt = try c.decode(Date.self, forKey: .startedAt)
        questions = try c.decode([Question].self, forKey: .questions)
        totalDurationSeconds = try c.decodeIfPresent(Int.self, forKey: .totalDurationSeconds)
            ?? (subject.secondsPerQuestion * questions.count)
        selectedAnswers = try c.decode([UUID: UUID].self, forKey: .selectedAnswers)
    }
}

struct TestResult: Identifiable, Codable {
    let id: UUID
    let userName: String
    let subject: Subject
    let testType: TestType
    let date: Date
    let module1Score: Int
    let module1Total: Int
    let module2Score: Int
    let module2Total: Int
    let isCompleted: Bool
    let finishReason: FinishReason
    let totalDurationSeconds: Int
    let elapsedSeconds: Int
    let remainingSeconds: Int
    let mistakes: [MistakeRecord]
    
    var totalScore: Int { module1Score + module2Score }
    var totalQuestions: Int { module1Total + module2Total }
    var finishedEarly: Bool { finishReason == .completed && remainingSeconds > 0 }
    
    init(
        id: UUID = UUID(),
        userName: String,
        subject: Subject,
        testType: TestType,
        date: Date,
        module1Score: Int,
        module1Total: Int,
        module2Score: Int,
        module2Total: Int,
        isCompleted: Bool,
        finishReason: FinishReason,
        totalDurationSeconds: Int,
        elapsedSeconds: Int,
        remainingSeconds: Int,
        mistakes: [MistakeRecord]
    ) {
        self.id = id
        self.userName = userName
        self.subject = subject
        self.testType = testType
        self.date = date
        self.module1Score = module1Score
        self.module1Total = module1Total
        self.module2Score = module2Score
        self.module2Total = module2Total
        self.isCompleted = isCompleted
        self.finishReason = finishReason
        self.totalDurationSeconds = totalDurationSeconds
        self.elapsedSeconds = elapsedSeconds
        self.remainingSeconds = remainingSeconds
        self.mistakes = mistakes
    }
    
    enum CodingKeys: String, CodingKey {
        case id, userName, subject, testType, date
        case module1Score, module1Total, module2Score, module2Total
        case isCompleted, finishReason
        case totalDurationSeconds, elapsedSeconds, remainingSeconds
        case mistakes
    }
    
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        userName = try c.decode(String.self, forKey: .userName)
        subject = try c.decode(Subject.self, forKey: .subject)
        testType = try c.decodeIfPresent(TestType.self, forKey: .testType) ?? .base
        date = try c.decode(Date.self, forKey: .date)
        module1Score = try c.decode(Int.self, forKey: .module1Score)
        module1Total = try c.decode(Int.self, forKey: .module1Total)
        module2Score = try c.decode(Int.self, forKey: .module2Score)
        module2Total = try c.decode(Int.self, forKey: .module2Total)
        isCompleted = try c.decode(Bool.self, forKey: .isCompleted)
        finishReason = try c.decodeIfPresent(FinishReason.self, forKey: .finishReason)
            ?? (isCompleted ? .completed : .exitedEarly)
        let defaultTotal = subject.secondsPerQuestion * (module1Total + module2Total)
        totalDurationSeconds = try c.decodeIfPresent(Int.self, forKey: .totalDurationSeconds) ?? defaultTotal
        elapsedSeconds = try c.decodeIfPresent(Int.self, forKey: .elapsedSeconds) ?? 0
        remainingSeconds = try c.decodeIfPresent(Int.self, forKey: .remainingSeconds) ?? max(0, totalDurationSeconds - elapsedSeconds)
        mistakes = try c.decodeIfPresent([MistakeRecord].self, forKey: .mistakes) ?? []
    }
}

// MARK: - Экспорт ошибок в JSON с инструкциями для ИИ

enum MistakesExportBuilder {
    // Порядок полей важен: ai_instructions объявляется первым, чтобы всегда быть в самом начале JSON.
    private struct Payload: Encodable {
        let ai_instructions: String
        let test_info: TestInfo
        let wrong_questions: [WrongQuestion]
    }
    
    private struct TestInfo: Encodable {
        let user_name: String
        let subject: String
        let test_type: String
        let date: String
        let finish_reason: String
        let score: Int
        let total_questions: Int
        let module1_score: Int
        let module1_total: Int
        let module2_score: Int
        let module2_total: Int
        let total_time_seconds: Int
        let total_time: String
        let elapsed_time_seconds: Int
        let elapsed_time: String
        let remaining_time_seconds: Int
        let remaining_time: String
        let finished_early: Bool
        let wrong_count: Int
    }
    
    private struct WrongQuestion: Encodable {
        let number: Int
        let module: Int
        let status: String
        let question: String
        let options: [String]
        let selected_answer: String?
        let correct_answer: String
    }
    
    static func makeJSON(for result: TestResult) -> String {
        let iso = ISO8601DateFormatter()
        let instructions = """
        Ты — преподаватель и помощник по подготовке к экзаменам. Пользователь прислал тебе JSON-файл с результатами своего тестирования, в котором собраны ТОЛЬКО те вопросы, на которые он дал неверный ответ (или не успел ответить).
        Твоя задача:
        1. Кратко оцени результат и время прохождения (учитывай, завершён ли тест досрочно или по истечении таймера).
        2. Разбери каждую ошибку из списка `wrong_questions`: объясни, почему выбранный вариант (`selected_answer`) неверен, и почему верен правильный вариант (`correct_answer`).
        3. Выдели слабые темы, которые встречаются чаще всего.
        4. В конце предложи пользователю короткую мини-проверку (повторный квиз) по этим темам, чтобы закрепить материал.
        """
        
        let testInfo = TestInfo(
            user_name: result.userName,
            subject: result.subject.rawValue,
            test_type: result.testType.rawValue,
            date: iso.string(from: result.date),
            finish_reason: result.finishReason.rawValue,
            score: result.totalScore,
            total_questions: result.totalQuestions,
            module1_score: result.module1Score,
            module1_total: result.module1Total,
            module2_score: result.module2Score,
            module2_total: result.module2Total,
            total_time_seconds: result.totalDurationSeconds,
            total_time: QuizTimeFormatter.formatHuman(result.totalDurationSeconds),
            elapsed_time_seconds: result.elapsedSeconds,
            elapsed_time: QuizTimeFormatter.formatHuman(result.elapsedSeconds),
            remaining_time_seconds: result.remainingSeconds,
            remaining_time: QuizTimeFormatter.formatHuman(result.remainingSeconds),
            finished_early: result.finishedEarly,
            wrong_count: result.mistakes.count
        )
        
        let wrongItems = result.mistakes.map { m in
            WrongQuestion(
                number: m.questionNumber,
                module: m.module,
                status: m.selectedOptionText == nil ? "unanswered" : "wrong",
                question: m.questionText,
                options: m.options,
                selected_answer: m.selectedOptionText,
                correct_answer: m.correctOptionText
            )
        }
        
        let payload = Payload(
            ai_instructions: instructions,
            test_info: testInfo,
            wrong_questions: wrongItems
        )
        
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(payload),
              let json = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return json
    }
}

// MARK: - Хранилище и состояние приложения

final class QuizStore: ObservableObject {
    @Published var history: [TestResult] = []
    @Published var activeAttempt: ActiveAttempt? = nil
    
    private let historyKey = "quiz_history_v1"
    private let activeAttemptKey = "quiz_active_attempt_v1"
    
    init() {
        loadHistory()
        recoverInterruptedAttemptIfNeeded()
    }
    
    func startAttempt(userName: String, subject: Subject, testType: TestType) {
        let sourceM1: [Question]
        let sourceM2: [Question]
        switch testType {
        case .base:
            sourceM1 = AnatomyQuestionBank.module1()
            sourceM2 = AnatomyQuestionBank.module2()
        case .fan:
            sourceM1 = AnatomyFanQuestionBank.module1()
            sourceM2 = AnatomyFanQuestionBank.module2()
        }
        
        let m1 = sourceM1
            .shuffled()
            .prefix(50)
            .map { q in
                Question(id: q.id, module: q.module, text: q.text, options: q.options.shuffled())
            }
        
        let m2 = sourceM2
            .shuffled()
            .prefix(50)
            .map { q in
                Question(id: q.id, module: q.module, text: q.text, options: q.options.shuffled())
            }
        
        let questions = Array(m1) + Array(m2)
        let totalDuration = subject.secondsPerQuestion * questions.count
        
        let attempt = ActiveAttempt(
            userName: userName.trimmingCharacters(in: .whitespacesAndNewlines),
            subject: subject,
            testType: testType,
            startedAt: Date(),
            totalDurationSeconds: totalDuration,
            questions: questions,
            selectedAnswers: [:]
        )
        
        activeAttempt = attempt
        persistActiveAttempt()
    }
    
    func selectAnswer(questionID: UUID, optionID: UUID) {
        guard var attempt = activeAttempt else { return }
        attempt.selectedAnswers[questionID] = optionID
        activeAttempt = attempt
        persistActiveAttempt()
    }
    
    func finishAttempt(reason: FinishReason) -> (TestResult, ActiveAttempt)? {
        guard let attempt = activeAttempt else { return nil }
        let result = buildResult(from: attempt, reason: reason)
        
        history.insert(result, at: 0)
        saveHistory()
        
        clearActiveAttempt()
        activeAttempt = nil
        
        return (result, attempt)
    }
    
    private func buildResult(from attempt: ActiveAttempt, reason: FinishReason) -> TestResult {
        var m1Score = 0
        var m1Total = 0
        var m2Score = 0
        var m2Total = 0
        var mistakes: [MistakeRecord] = []
        
        for (idx, q) in attempt.questions.enumerated() {
            let selectedID = attempt.selectedAnswers[q.id]
            let selectedOption = q.options.first(where: { $0.id == selectedID })
            let correctOption = q.options.first(where: { $0.isCorrect })
            let isCorrect = selectedOption?.isCorrect ?? false
            
            if q.module == 1 {
                m1Total += 1
                if isCorrect { m1Score += 1 }
            } else {
                m2Total += 1
                if isCorrect { m2Score += 1 }
            }
            
            if !isCorrect {
                mistakes.append(
                    MistakeRecord(
                        questionNumber: idx + 1,
                        module: q.module,
                        questionText: q.text,
                        options: q.options.map(\.text),
                        selectedOptionText: selectedOption?.text,
                        correctOptionText: correctOption?.text ?? ""
                    )
                )
            }
        }
        
        let rawElapsed = Int(Date().timeIntervalSince(attempt.startedAt))
        let elapsed = min(attempt.totalDurationSeconds, max(0, rawElapsed))
        let remaining = reason == .timeout ? 0 : max(0, attempt.totalDurationSeconds - elapsed)
        
        return TestResult(
            id: UUID(),
            userName: attempt.userName,
            subject: attempt.subject,
            testType: attempt.testType,
            date: Date(),
            module1Score: m1Score,
            module1Total: m1Total,
            module2Score: m2Score,
            module2Total: m2Total,
            isCompleted: reason == .completed,
            finishReason: reason,
            totalDurationSeconds: attempt.totalDurationSeconds,
            elapsedSeconds: reason == .timeout ? attempt.totalDurationSeconds : elapsed,
            remainingSeconds: remaining,
            mistakes: mistakes
        )
    }
    
    private func loadHistory() {
        guard let data = UserDefaults.standard.data(forKey: historyKey),
              let decoded = try? JSONDecoder().decode([TestResult].self, from: data) else {
            return
        }
        history = decoded
    }
    
    private func saveHistory() {
        if let encoded = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(encoded, forKey: historyKey)
        }
    }
    
    private func persistActiveAttempt() {
        guard let attempt = activeAttempt,
              let encoded = try? JSONEncoder().encode(attempt) else { return }
        UserDefaults.standard.set(encoded, forKey: activeAttemptKey)
    }
    
    private func clearActiveAttempt() {
        UserDefaults.standard.removeObject(forKey: activeAttemptKey)
    }
    
    private func recoverInterruptedAttemptIfNeeded() {
        guard let data = UserDefaults.standard.data(forKey: activeAttemptKey),
              let unfinished = try? JSONDecoder().decode(ActiveAttempt.self, from: data) else {
            return
        }
        let elapsed = Int(Date().timeIntervalSince(unfinished.startedAt))
        let reason: FinishReason = elapsed >= unfinished.totalDurationSeconds ? .timeout : .exitedEarly
        let result = buildResult(from: unfinished, reason: reason)
        history.insert(result, at: 0)
        saveHistory()
        clearActiveAttempt()
    }
}

// MARK: - Навигация между экранами

enum AppScreen {
    case menu
    case history
    case nameInput(Subject, TestType)
    case quiz
    case result(TestResult, ActiveAttempt)
}

struct ContentView: View {
    @StateObject private var store = QuizStore()
    @State private var screen: AppScreen = .menu
    
    var body: some View {
        Group {
            switch screen {
            case .menu:
                MainMenuView(
                    onSelectSubject: { subject, testType in
                        screen = .nameInput(subject, testType)
                    },
                    onOpenHistory: {
                        screen = .history
                    }
                )
            case .history:
                HistoryView(
                    history: store.history,
                    onBack: { screen = .menu }
                )
            case .nameInput(let subject, let testType):
                NameInputView(
                    subject: subject,
                    testType: testType,
                    onBack: { screen = .menu },
                    onStart: { name in
                        store.startAttempt(userName: name, subject: subject, testType: testType)
                        screen = .quiz
                    }
                )
            case .quiz:
                if let attempt = store.activeAttempt {
                    QuizView(
                        attempt: attempt,
                        onSelectOption: { qID, oID in
                            store.selectAnswer(questionID: qID, optionID: oID)
                        },
                        onExitIncomplete: {
                            _ = store.finishAttempt(reason: .exitedEarly)
                            screen = .menu
                        },
                        onSubmitComplete: {
                            if let finished = store.finishAttempt(reason: .completed) {
                                screen = .result(finished.0, finished.1)
                            }
                        },
                        onTimeExpired: {
                            if let finished = store.finishAttempt(reason: .timeout) {
                                screen = .result(finished.0, finished.1)
                            }
                        }
                    )
                }
            case .result(let result, let attempt):
                ResultView(
                    result: result,
                    attempt: attempt,
                    onClose: { screen = .menu }
                )
            }
        }
    }
}

// MARK: - Главная страница

struct MainMenuView: View {
    let onSelectSubject: (Subject, TestType) -> Void
    let onOpenHistory: () -> Void
    
    @State private var selectedTestType: TestType = .base
    
    var body: some View {
        VStack(spacing: 24) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Тестовик")
                        .font(.largeTitle.bold())
                    Text("Выберите режим и предмет для начала тестирования")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(action: onOpenHistory) {
                    Label("История", systemImage: "clock.arrow.circlepath")
                        .font(.headline)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color.blue.opacity(0.12))
                        .foregroundStyle(.blue)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
            .padding(.top, 16)
            
            // Выбор режима: Базовый тест / Фан тест
            VStack(alignment: .leading, spacing: 8) {
                Picker("Режим теста", selection: $selectedTestType) {
                    ForEach(TestType.allCases) { type in
                        Text(type.rawValue).tag(type)
                    }
                }
                .pickerStyle(.segmented)
                
                HStack(spacing: 8) {
                    Image(systemName: selectedTestType == .base ? "doc.text.fill" : "person.2.fill")
                        .foregroundStyle(selectedTestType == .base ? .blue : .purple)
                    Text(selectedTestType.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.horizontal, 4)
            }
            .padding(14)
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
                ForEach(Subject.allCases) { subject in
                    let available = subject.isAvailable(for: selectedTestType)
                    Button {
                        if available {
                            onSelectSubject(subject, selectedTestType)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(subject.rawValue)
                                    .font(.title2.bold())
                                    .foregroundStyle(available ? .primary : .secondary)
                                Spacer()
                                Image(systemName: available ? "chevron.right.circle.fill" : "lock.fill")
                                    .font(.title2)
                                    .foregroundStyle(available ? (selectedTestType == .base ? .blue : .purple) : .secondary)
                            }
                            Text(subject.totalInfo(for: selectedTestType))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .padding(20)
                        .frame(maxWidth: .infinity, minHeight: 110, alignment: .leading)
                        .background(available ? Color(.secondarySystemBackground) : Color(.tertiarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                    .disabled(!available)
                }
            }
            
            Spacer()
        }
        .padding(24)
    }
}

// MARK: - Экран 0: Ввод имени (со встроенной клавиатурой)

struct NameInputView: View {
    let subject: Subject
    let testType: TestType
    let onBack: () -> Void
    let onStart: (String) -> Void
    
    @State private var userName: String = ""
    @State private var isRussian: Bool = true
    @State private var isUppercased: Bool = true // первая буква заглавная
    
    private var isValidName: Bool {
        !userName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    private var totalTimeText: String {
        QuizTimeFormatter.formatHuman(subject.secondsPerQuestion * 100)
    }
    
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Button(action: onBack) {
                    Label("Назад", systemImage: "chevron.left")
                        .font(.headline)
                }
                Spacer()
            }
            
            Spacer(minLength: 4)
            
            VStack(spacing: 12) {
                HStack(spacing: 10) {
                    Text(subject.rawValue)
                        .font(.largeTitle.bold())
                    Text(testType.rawValue)
                        .font(.subheadline.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(testType == .base ? Color.blue.opacity(0.15) : Color.purple.opacity(0.15))
                        .foregroundStyle(testType == .base ? .blue : .purple)
                        .clipShape(Capsule())
                }
                Text("Введите имя перед началом теста. Оно сохранится в истории результатов.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: 460)
                
                // Кастомное поле ввода (не зависит от системной клавиатуры)
                HStack {
                    if userName.isEmpty {
                        Text("Имя участника")
                            .foregroundStyle(.tertiary)
                    } else {
                        Text(userName)
                            .foregroundStyle(.primary)
                    }
                    
                    // Имитация курсора
                    Rectangle()
                        .fill(Color.blue)
                        .frame(width: 2, height: 24)
                    
                    Spacer()
                    
                    if !userName.isEmpty {
                        Button {
                            userName = ""
                            isUppercased = true
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .font(.title3)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: 440)
                .background(Color(.secondarySystemBackground))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.blue.opacity(0.6), lineWidth: 1.5)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12))
                
                Button {
                    onStart(userName)
                } label: {
                    Text("Начать тест (100 вопросов • \(totalTimeText))")
                        .font(.headline)
                        .frame(maxWidth: 440)
                        .padding(.vertical, 13)
                        .background(isValidName ? Color.blue : Color.gray.opacity(0.35))
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .disabled(!isValidName)
            }
            
            Spacer(minLength: 4)
            
            // Встроенная клавиатура
            CustomKeyboardView(
                text: $userName,
                isRussian: $isRussian,
                isUppercased: $isUppercased,
                onReturn: {
                    if isValidName { onStart(userName) }
                }
            )
            .frame(maxWidth: 760)
        }
        .padding(20)
    }
}

// MARK: - Ручная клавиатура (РУС / ENG)

struct CustomKeyboardView: View {
    @Binding var text: String
    @Binding var isRussian: Bool
    @Binding var isUppercased: Bool
    let onReturn: () -> Void
    
    private let ruRows: [[String]] = [
        ["й", "ц", "у", "к", "е", "н", "г", "ш", "щ", "з", "х", "ъ"],
        ["ф", "ы", "в", "а", "п", "р", "о", "л", "д", "ж", "э"],
        ["я", "ч", "с", "м", "и", "т", "ь", "б", "ю"]
    ]
    
    private let enRows: [[String]] = [
        ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"],
        ["a", "s", "d", "f", "g", "h", "j", "k", "l"],
        ["z", "x", "c", "v", "b", "n", "m"]
    ]
    
    private var rows: [[String]] {
        isRussian ? ruRows : enRows
    }
    
    var body: some View {
        VStack(spacing: 8) {
            ForEach(rows.indices, id: \.self) { rowIndex in
                HStack(spacing: 6) {
                    if rowIndex == 2 {
                        // Shift
                        Button {
                            isUppercased.toggle()
                        } label: {
                            Image(systemName: isUppercased ? "shift.fill" : "shift")
                                .font(.headline)
                                .frame(width: 52, height: 46)
                                .background(isUppercased ? Color.blue.opacity(0.2) : Color(.systemGray4))
                                .foregroundStyle(isUppercased ? .blue : .primary)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                    
                    ForEach(rows[rowIndex], id: \.self) { key in
                        let displayKey = isUppercased ? key.uppercased() : key
                        Button {
                            text.append(displayKey)
                            if isUppercased { isUppercased = false }
                        } label: {
                            Text(displayKey)
                                .font(.title3.weight(.medium))
                                .frame(maxWidth: .infinity, minHeight: 46)
                                .background(Color(.systemBackground))
                                .foregroundStyle(.primary)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .shadow(color: .black.opacity(0.08), radius: 1, y: 1)
                        }
                        .buttonStyle(.plain)
                    }
                    
                    if rowIndex == 2 {
                        // Backspace
                        Button {
                            if !text.isEmpty {
                                text.removeLast()
                            }
                            if text.isEmpty {
                                isUppercased = true
                            }
                        } label: {
                            Image(systemName: "delete.left")
                                .font(.headline)
                                .frame(width: 52, height: 46)
                                .background(Color(.systemGray4))
                                .foregroundStyle(.primary)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
            }
            
            // Нижний ряд: язык, пробел, готово
            HStack(spacing: 8) {
                Button {
                    isRussian.toggle()
                } label: {
                    Text(isRussian ? "ENG" : "РУС")
                        .font(.headline)
                        .frame(width: 72, height: 46)
                        .background(Color(.systemGray4))
                        .foregroundStyle(.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                
                Button {
                    text.append(" ")
                    isUppercased = true // удобно для ввода фамилии после имени
                } label: {
                    Text("Пробел")
                        .font(.body)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(Color(.systemBackground))
                        .foregroundStyle(.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .shadow(color: .black.opacity(0.08), radius: 1, y: 1)
                }
                
                Button {
                    onReturn()
                } label: {
                    Text("Начать")
                        .font(.headline)
                        .frame(width: 96, height: 46)
                        .background(Color.blue)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
        }
        .padding(10)
        .background(Color(.systemGray5))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
// MARK: - Экран теста с умной сеткой 1–100

struct QuizView: View {
    let attempt: ActiveAttempt
    let onSelectOption: (UUID, UUID) -> Void
    let onExitIncomplete: () -> Void
    let onSubmitComplete: () -> Void
    let onTimeExpired: () -> Void
    
    @State private var currentIndex: Int = 0 // 0...99
    @State private var activeDecade: Int = 1 // 1...10
    @State private var showExitAlert: Bool = false
    @State private var remainingSeconds: Int = 0
    @State private var didExpire: Bool = false
    
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    private let optionLabels = ["А", "Б", "В", "Г", "Д", "Е", "Ж"]
    
    private func optionLabel(at index: Int) -> String {
        index < optionLabels.count ? optionLabels[index] : "\(index + 1)"
    }
    
    private var currentQuestion: Question {
        attempt.questions[currentIndex]
    }
    
    private var answeredCount: Int {
        attempt.selectedAnswers.count
    }
    
    private var allAnswered: Bool {
        answeredCount == attempt.questions.count
    }
    
    private var timerColor: Color {
        if remainingSeconds <= 120 { return .red }
        if remainingSeconds <= 600 { return .orange }
        return .primary
    }
    
    private var smartGridItems: [Int] {
        var items: [Int] = []
        for decade in 1...10 {
            if decade == activeDecade {
                let start = (decade - 1) * 10 + 1
                let end = decade * 10
                items.append(contentsOf: start...end)
            } else {
                items.append(decade * 10)
            }
        }
        return items
    }
    
    private var moduleHeaderText: String {
        if currentIndex < 50 {
            return "Модуль 1 • Вопрос \(currentIndex + 1) из 50"
        } else {
            return "Модуль 2 • Вопрос \(currentIndex - 49) из 50"
        }
    }
    
    private func syncRemainingTime() {
        let elapsed = Int(Date().timeIntervalSince(attempt.startedAt))
        let left = max(0, attempt.totalDurationSeconds - elapsed)
        remainingSeconds = left
        if left <= 0 && !didExpire {
            didExpire = true
            onTimeExpired()
        }
    }
    
    var body: some View {
        HStack(spacing: 0) {
            // Основная область вопроса
            VStack(spacing: 20) {
                // Верхняя панель
                HStack {
                    Button {
                        showExitAlert = true
                    } label: {
                        Label("В меню", systemImage: "chevron.left")
                            .font(.headline)
                    }
                    
                    Spacer()
                    
                    VStack(spacing: 2) {
                        HStack(spacing: 8) {
                            Text(moduleHeaderText)
                                .font(.headline)
                            Text(attempt.testType.shortTitle)
                                .font(.caption2.bold())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(attempt.testType == .base ? Color.blue.opacity(0.15) : Color.purple.opacity(0.15))
                                .foregroundStyle(attempt.testType == .base ? .blue : .purple)
                                .clipShape(Capsule())
                        }
                        Text("Отвечено: \(answeredCount) / \(attempt.questions.count)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    Spacer()
                    
                    // Таймер обратного отсчёта
                    HStack(spacing: 5) {
                        Image(systemName: "timer")
                        Text(QuizTimeFormatter.formatCountdown(remainingSeconds))
                            .monospacedDigit()
                    }
                    .font(.headline)
                    .foregroundStyle(timerColor)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(timerColor == .red ? Color.red.opacity(0.14) : timerColor == .orange ? Color.orange.opacity(0.14) : Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    
                    Button("Отправить") {
                        onSubmitComplete()
                    }
                    .font(.headline)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(allAnswered ? Color.green : Color.gray.opacity(0.3))
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .disabled(!allAnswered)
                }
                
                Divider()
                
                // Текст вопроса и варианты
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Text(currentQuestion.text)
                            .font(.title3.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                        
                        VStack(spacing: 12) {
                            ForEach(Array(currentQuestion.options.enumerated()), id: \.element.id) { idx, option in
                                let isSelected = attempt.selectedAnswers[currentQuestion.id] == option.id
                                Button {
                                    onSelectOption(currentQuestion.id, option.id)
                                } label: {
                                    HStack(spacing: 12) {
                                        Text(optionLabel(at: idx))
                                            .font(.headline)
                                            .frame(width: 34, height: 34)
                                            .background(isSelected ? Color.blue : Color(.systemGray5))
                                            .foregroundStyle(isSelected ? .white : .primary)
                                            .clipShape(Circle())
                                        
                                        Text(option.text)
                                            .font(.body)
                                            .foregroundStyle(.primary)
                                            .multilineTextAlignment(.leading)
                                        
                                        Spacer()
                                    }
                                    .padding(14)
                                    .background(isSelected ? Color.blue.opacity(0.12) : Color(.secondarySystemBackground))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.vertical, 8)
                }
                
                // Нижняя навигация
                HStack {
                    Button {
                        goToQuestion(currentIndex - 1)
                    } label: {
                        Label("Предыдущий", systemImage: "arrow.left")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color(.secondarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .disabled(currentIndex == 0)
                    
                    Button {
                        goToQuestion(currentIndex + 1)
                    } label: {
                        HStack {
                            Text("Следующий")
                            Image(systemName: "arrow.right")
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(currentIndex < attempt.questions.count - 1 ? Color.blue : Color.gray.opacity(0.3))
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .disabled(currentIndex == attempt.questions.count - 1)
                }
            }
            .padding(20)
            
            Divider()
            
            // Умная боковая сетка справа (1–100)
            ScrollView {
                VStack(spacing: 6) {
                    Text("1–100")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 4)
                    
                    ForEach(smartGridItems, id: \.self) { number in
                        let qIndex = number - 1
                        let qID = attempt.questions[qIndex].id
                        let isAnswered = attempt.selectedAnswers[qID] != nil
                        let isCurrent = qIndex == currentIndex
                        let isDecadeMarker = (number % 10 == 0) && (((number - 1) / 10) + 1 != activeDecade)
                        
                        Button {
                            let targetDecade = ((number - 1) / 10) + 1
                            activeDecade = targetDecade
                            currentIndex = qIndex
                        } label: {
                            Text("\(number)")
                                .font(isDecadeMarker ? .caption.bold() : .callout.weight(isCurrent ? .bold : .regular))
                                .frame(width: 52, height: 32)
                                .background(
                                    isCurrent ? Color.blue :
                                        isAnswered ? Color.green.opacity(0.25) :
                                        isDecadeMarker ? Color(.systemGray5) :
                                        Color(.secondarySystemBackground)
                                )
                                .foregroundStyle(isCurrent ? .white : .primary)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 16)
                .padding(.horizontal, 10)
            }
            .frame(width: 78)
            .background(Color(.systemGroupedBackground))
        }
        .onAppear {
            syncRemainingTime()
        }
        .onReceive(timer) { _ in
            syncRemainingTime()
        }
        .alert("Выйти в меню?", isPresented: $showExitAlert) {
            Button("Остаться", role: .cancel) {}
            Button("Завершить и сохранить", role: .destructive) {
                onExitIncomplete()
            }
        } message: {
            Text("Тест не завершён. При выходе он автоматически закроется и сохранится в историю с текущими ответами и затраченным временем.")
        }
    }
    
    private func goToQuestion(_ index: Int) {
        guard index >= 0 && index < attempt.questions.count else { return }
        currentIndex = index
        activeDecade = (index / 10) + 1
    }
}

// MARK: - Экран итогов и разбора ошибок (одноразовый просмотр)

struct ResultView: View {
    let result: TestResult
    let attempt: ActiveAttempt
    let onClose: () -> Void
    
    @State private var copiedJSON: Bool = false
    
    private let optionLabels = ["А", "Б", "В", "Г", "Д", "Е", "Ж"]
    
    private func optionLabel(at index: Int) -> String {
        index < optionLabels.count ? optionLabels[index] : "\(index + 1)"
    }
    
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Результаты: \(result.userName)")
                        .font(.title.bold())
                    HStack(spacing: 8) {
                        Text("\(result.subject.rawValue) • \(result.testType.rawValue) • \(result.date.formatted(date: .abbreviated, time: .omitted))")
                            .foregroundStyle(.secondary)
                        if result.finishReason == .timeout {
                            Text("Время вышло")
                                .font(.caption2.bold())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.red.opacity(0.2))
                                .foregroundStyle(.red)
                                .clipShape(Capsule())
                        } else if result.finishedEarly {
                            Text("Завершено досрочно")
                                .font(.caption2.bold())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.blue.opacity(0.15))
                                .foregroundStyle(.blue)
                                .clipShape(Capsule())
                        }
                    }
                }
                Spacer()
                
                Button {
                    UIPasteboard.general.string = MistakesExportBuilder.makeJSON(for: result)
                    copiedJSON = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                        copiedJSON = false
                    }
                } label: {
                    Label(copiedJSON ? "Скопировано" : "JSON ошибок", systemImage: copiedJSON ? "checkmark" : "doc.on.doc")
                        .font(.headline)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(copiedJSON ? Color.green.opacity(0.18) : Color.orange.opacity(0.16))
                        .foregroundStyle(copiedJSON ? .green : .orange)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                
                Button("Закрыть") {
                    onClose()
                }
                .font(.headline)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(Color.blue)
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            
            HStack(spacing: 12) {
                scoreCard(title: "Модуль 1", value: "\(result.module1Score) / \(result.module1Total)")
                scoreCard(title: "Модуль 2", value: "\(result.module2Score) / \(result.module2Total)")
                scoreCard(title: "Итого", value: "\(result.totalScore) / \(result.totalQuestions)")
                scoreCard(title: "Потрачено", value: QuizTimeFormatter.formatHuman(result.elapsedSeconds))
                scoreCard(title: "Осталось", value: QuizTimeFormatter.formatHuman(result.remainingSeconds))
            }
            
            Divider()
            
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(attempt.questions.enumerated()), id: \.element.id) { idx, q in
                        let selectedID = attempt.selectedAnswers[q.id]
                        let isCorrect = q.options.first(where: { $0.id == selectedID })?.isCorrect ?? false
                        
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(idx < 50 ? "М1 • №\(idx + 1)" : "М2 • №\(idx - 49)")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(isCorrect ? Color.green.opacity(0.2) : Color.red.opacity(0.2))
                                    .foregroundStyle(isCorrect ? .green : .red)
                                    .clipShape(Capsule())
                                Spacer()
                                Text(isCorrect ? "Верно" : (selectedID == nil ? "Без ответа" : "Ошибка"))
                                    .font(.caption.bold())
                                    .foregroundStyle(isCorrect ? .green : .red)
                            }
                            
                            Text(q.text)
                                .font(.headline)
                            
                            ForEach(Array(q.options.enumerated()), id: \.element.id) { oIdx, opt in
                                let wasChosen = opt.id == selectedID
                                HStack {
                                    Text("\(optionLabel(at: oIdx))) \(opt.text)")
                                        .font(.subheadline)
                                    Spacer()
                                    if opt.isCorrect {
                                        Text("Верный")
                                            .font(.caption.bold())
                                            .foregroundStyle(.green)
                                    } else if wasChosen {
                                        Text("Ваш выбор")
                                            .font(.caption.bold())
                                            .foregroundStyle(.red)
                                    }
                                }
                                .padding(8)
                                .background(
                                    opt.isCorrect ? Color.green.opacity(0.14) :
                                        wasChosen ? Color.red.opacity(0.14) :
                                        Color.clear
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }
                        .padding(14)
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
        }
        .padding(20)
    }
    
    private func scoreCard(title: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.bold())
                .minimumScaleFactor(0.75)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 6)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - История пройденных тестов

struct HistoryView: View {
    let history: [TestResult]
    let onBack: () -> Void
    
    @State private var copiedResultID: UUID? = nil
    
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Button(action: onBack) {
                    Label("Назад", systemImage: "chevron.left")
                        .font(.headline)
                }
                Spacer()
                Text("История тестов")
                    .font(.title2.bold())
                Spacer()
                Color.clear.frame(width: 70, height: 1)
            }
            
            if history.isEmpty {
                Spacer()
                Text("Пока нет сохранённых попыток.")
                    .foregroundStyle(.secondary)
                Spacer()
            } else {
                List(history) { item in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 8) {
                                    Text(item.userName)
                                        .font(.headline)
                                    Text(item.testType.shortTitle)
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(item.testType == .base ? Color.blue.opacity(0.15) : Color.purple.opacity(0.15))
                                        .foregroundStyle(item.testType == .base ? .blue : .purple)
                                        .clipShape(Capsule())
                                    if item.finishReason == .timeout {
                                        Text("время вышло")
                                            .font(.caption2.bold())
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color.red.opacity(0.2))
                                            .foregroundStyle(.red)
                                            .clipShape(Capsule())
                                    } else if !item.isCompleted {
                                        Text("не завершён")
                                            .font(.caption2.bold())
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color.orange.opacity(0.2))
                                            .foregroundStyle(.orange)
                                            .clipShape(Capsule())
                                    } else if item.finishedEarly {
                                        Text("досрочно")
                                            .font(.caption2.bold())
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color.blue.opacity(0.12))
                                            .foregroundStyle(.blue)
                                            .clipShape(Capsule())
                                    }
                                }
                                Text("\(item.subject.rawValue) • \(item.date.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(item.totalScore) / \(item.totalQuestions)")
                                    .font(.headline)
                                Text("М1: \(item.module1Score)/\(item.module1Total) • М2: \(item.module2Score)/\(item.module2Total)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        
                        HStack(spacing: 12) {
                            Label(
                                "Сдавал: \(QuizTimeFormatter.formatHuman(item.elapsedSeconds)) • Осталось: \(QuizTimeFormatter.formatHuman(item.remainingSeconds))",
                                systemImage: "timer"
                            )
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            
                            Spacer()
                            
                            Button {
                                UIPasteboard.general.string = MistakesExportBuilder.makeJSON(for: item)
                                copiedResultID = item.id
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                                    if copiedResultID == item.id {
                                        copiedResultID = nil
                                    }
                                }
                            } label: {
                                let isCopied = copiedResultID == item.id
                                Label(
                                    isCopied ? "Скопировано" : "Копировать JSON (\(item.mistakes.count))",
                                    systemImage: isCopied ? "checkmark" : "doc.on.doc"
                                )
                                .font(.caption.bold())
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(isCopied ? Color.green.opacity(0.18) : Color.orange.opacity(0.16))
                                .foregroundStyle(isCopied ? .green : .orange)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                    .padding(.vertical, 6)
                }
                .listStyle(.insetGrouped)
            }
        }
        .padding(20)
    }
}
