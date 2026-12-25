import SwiftUI

// MARK: - Модели данных

enum Subject: String, CaseIterable, Identifiable, Codable {
    case anatomy = "Анатомия"
    case chemistry = "Химия"
    case genetics = "Генетика"
    case history = "История"
    
    var id: String { rawValue }
    
    var isAvailable: Bool {
        self == .anatomy
    }
    
    var totalInfo: String {
        switch self {
        case .anatomy: return "375 вопросов • тест по 100 (50+50)"
        case .chemistry: return "139 вопросов • скоро"
        case .genetics: return "113 вопросов • скоро"
        case .history: return "120 вопросов • скоро"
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

struct ActiveAttempt: Codable {
    let userName: String
    let subject: Subject
    let startedAt: Date
    let questions: [Question] // ровно 100: [0..<50] модуль 1, [50..<100] модуль 2
    var selectedAnswers: [UUID: UUID] // [questionID: selectedOptionID]
}

struct TestResult: Identifiable, Codable {
    let id: UUID
    let userName: String
    let subject: Subject
    let date: Date
    let module1Score: Int
    let module1Total: Int
    let module2Score: Int
    let module2Total: Int
    let isCompleted: Bool
    
    var totalScore: Int { module1Score + module2Score }
    var totalQuestions: Int { module1Total + module2Total }
}

// MARK: - Демо-база вопросов по анатомии (для проверки логики)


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
    
    func startAttempt(userName: String, subject: Subject) {
        let m1 = AnatomyQuestionBank.module1()
            .shuffled()
            .prefix(50)
            .map { q in
                Question(id: q.id, module: q.module, text: q.text, options: q.options.shuffled())
            }
        
        let m2 = AnatomyQuestionBank.module2()
            .shuffled()
            .prefix(50)
            .map { q in
                Question(id: q.id, module: q.module, text: q.text, options: q.options.shuffled())
            }
        
        let attempt = ActiveAttempt(
            userName: userName.trimmingCharacters(in: .whitespacesAndNewlines),
            subject: subject,
            startedAt: Date(),
            questions: Array(m1) + Array(m2),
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
    
    func finishAttempt(isCompleted: Bool) -> (TestResult, ActiveAttempt)? {
        guard let attempt = activeAttempt else { return nil }
        let result = buildResult(from: attempt, isCompleted: isCompleted)
        
        history.insert(result, at: 0)
        saveHistory()
        
        clearActiveAttempt()
        activeAttempt = nil
        
        return (result, attempt)
    }
    
    private func buildResult(from attempt: ActiveAttempt, isCompleted: Bool) -> TestResult {
        var m1Score = 0
        var m1Total = 0
        var m2Score = 0
        var m2Total = 0
        
        for q in attempt.questions {
            let selectedID = attempt.selectedAnswers[q.id]
            let isCorrect = q.options.first(where: { $0.id == selectedID })?.isCorrect ?? false
            if q.module == 1 {
                m1Total += 1
                if isCorrect { m1Score += 1 }
            } else {
                m2Total += 1
                if isCorrect { m2Score += 1 }
            }
        }
        
        return TestResult(
            id: UUID(),
            userName: attempt.userName,
            subject: attempt.subject,
            date: Date(),
            module1Score: m1Score,
            module1Total: m1Total,
            module2Score: m2Score,
            module2Total: m2Total,
            isCompleted: isCompleted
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
        let result = buildResult(from: unfinished, isCompleted: false)
        history.insert(result, at: 0)
        saveHistory()
        clearActiveAttempt()
    }
}

// MARK: - Навигация между экранами

enum AppScreen {
    case menu
    case history
    case nameInput(Subject)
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
                    onSelectSubject: { subject in
                        screen = .nameInput(subject)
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
            case .nameInput(let subject):
                NameInputView(
                    subject: subject,
                    onBack: { screen = .menu },
                    onStart: { name in
                        store.startAttempt(userName: name, subject: subject)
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
                            _ = store.finishAttempt(isCompleted: false)
                            screen = .menu
                        },
                        onSubmitComplete: {
                            if let finished = store.finishAttempt(isCompleted: true) {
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
    let onSelectSubject: (Subject) -> Void
    let onOpenHistory: () -> Void
    
    var body: some View {
        VStack(spacing: 24) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Тестовик")
                        .font(.largeTitle.bold())
                    Text("Выберите предмет для начала тестирования")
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
            
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
                ForEach(Subject.allCases) { subject in
                    Button {
                        if subject.isAvailable {
                            onSelectSubject(subject)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(subject.rawValue)
                                    .font(.title2.bold())
                                    .foregroundStyle(subject.isAvailable ? .primary : .secondary)
                                Spacer()
                                Image(systemName: subject.isAvailable ? "chevron.right.circle.fill" : "lock.fill")
                                    .font(.title2)
                                    .foregroundStyle(subject.isAvailable ? .blue : .secondary)
                            }
                            Text(subject.totalInfo)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .padding(20)
                        .frame(maxWidth: .infinity, minHeight: 110, alignment: .leading)
                        .background(subject.isAvailable ? Color(.secondarySystemBackground) : Color(.tertiarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                    .disabled(!subject.isAvailable)
                }
            }
            
            Spacer()
        }
        .padding(24)
    }
}

// MARK: - Экран 0: Ввод имени
// MARK: - Экран 0: Ввод имени (со встроенной клавиатурой)

struct NameInputView: View {
    let subject: Subject
    let onBack: () -> Void
    let onStart: (String) -> Void
    
    @State private var userName: String = ""
    @State private var isRussian: Bool = true
    @State private var isUppercased: Bool = true // первая буква заглавная
    
    private var isValidName: Bool {
        !userName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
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
                Text(subject.rawValue)
                    .font(.largeTitle.bold())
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
                    Text("Начать тест (100 вопросов)")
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
    
    @State private var currentIndex: Int = 0 // 0...99
    @State private var activeDecade: Int = 1 // 1...10
    @State private var showExitAlert: Bool = false
    
    private let optionLabels = ["А", "Б", "В", "Г"]
    
    private var currentQuestion: Question {
        attempt.questions[currentIndex]
    }
    
    private var answeredCount: Int {
        attempt.selectedAnswers.count
    }
    
    private var allAnswered: Bool {
        answeredCount == attempt.questions.count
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
                        Text(moduleHeaderText)
                            .font(.headline)
                        Text("Отвечено: \(answeredCount) / \(attempt.questions.count)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    Spacer()
                    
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
                                        Text(optionLabels[idx])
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
        .alert("Выйти в меню?", isPresented: $showExitAlert) {
            Button("Остаться", role: .cancel) {}
            Button("Завершить и сохранить", role: .destructive) {
                onExitIncomplete()
            }
        } message: {
            Text("Тест не завершён. При выходе он автоматически закроется и сохранится в историю с текущими ответами.")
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
    
    private let optionLabels = ["А", "Б", "В", "Г"]
    
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Результаты: \(result.userName)")
                        .font(.title.bold())
                    Text("\(result.subject.rawValue) • \(result.date.formatted(date: .abbreviated, time: .omitted))")
                        .foregroundStyle(.secondary)
                }
                Spacer()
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
                                Text(isCorrect ? "Верно" : "Ошибка")
                                    .font(.caption.bold())
                                    .foregroundStyle(isCorrect ? .green : .red)
                            }
                            
                            Text(q.text)
                                .font(.headline)
                            
                            ForEach(Array(q.options.enumerated()), id: \.element.id) { oIdx, opt in
                                let wasChosen = opt.id == selectedID
                                HStack {
                                    Text("\(optionLabels[oIdx])) \(opt.text)")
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
                .font(.title2.bold())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - История пройденных тестов

struct HistoryView: View {
    let history: [TestResult]
    let onBack: () -> Void
    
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
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Text(item.userName)
                                    .font(.headline)
                                if !item.isCompleted {
                                    Text("не завершён")
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.orange.opacity(0.2))
                                        .foregroundStyle(.orange)
                                        .clipShape(Capsule())
                                }
                            }
                            Text("\(item.subject.rawValue) • \(item.date.formatted(date: .abbreviated, time: .omitted))")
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
                    .padding(.vertical, 4)
                }
                .listStyle(.insetGrouped)
            }
        }
        .padding(20)
    }
}
