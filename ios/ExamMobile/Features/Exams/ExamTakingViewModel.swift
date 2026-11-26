import Foundation
import Combine

struct LocalAnswer: Equatable {
    var answerJson: String?
    var answerText: String = ""
    var flagged: Bool = false
}

struct QuestionUnit: Identifiable {
    let id: String
    let group: QuestionGroup?
    let questions: [Question]
}

/// 作答状态机：开考/续考 → 题组单元 → 逐题防抖保存 → 心跳校准 → 交卷（自动/手动）。
final class ExamTakingViewModel: ObservableObject {
    @Published var state: UiState<AttemptState> = .loading
    @Published var currentIndex = 0
    @Published var remaining = 0
    @Published var answers: [String: LocalAnswer] = [:]
    @Published var fillValues: [String: [String]] = [:]
    @Published var saveStatus: [String: String] = [:]
    @Published var submitting = false
    @Published var toast: String?
    @Published var submittedAttemptId: String?
    @Published var antiCheat: AntiCheatRuntime = AntiCheatRuntime()
    @Published var locked = false
    @Published var lockRemaining = 0
    @Published var warningText = ""
    @Published var riskScore = 0

    let examId: String
    private let repository: CandidateRepository

    private var countdownTask: Task<Void, Never>?
    private var heartbeatTask: Task<Void, Never>?
    private var lockTask: Task<Void, Never>?
    private var debounceTasks: [String: Task<Void, Never>] = [:]
    private var localDeadline = Date()
    private var autoSubmitting = false
    private var lastEvent: [String: Date] = [:]
    private let deviceId = TokenStore.deviceId()

    init(examId: String, repository: CandidateRepository) {
        self.examId = examId
        self.repository = repository
    }

    var attempt: AttemptState? { state.value }
    var questions: [Question] { attempt?.questions ?? [] }

    var units: [QuestionUnit] {
        var result: [QuestionUnit] = []
        var seen = Set<String>()
        for question in questions {
            if let group = question.group, let groupNo = group.groupNo, !groupNo.isEmpty {
                if seen.contains(groupNo) { continue }
                seen.insert(groupNo)
                result.append(QuestionUnit(
                    id: "G:" + groupNo,
                    group: group,
                    questions: questions.filter { $0.group?.groupNo == groupNo }
                ))
            } else {
                result.append(QuestionUnit(
                    id: "Q:" + (question.paperQuestionId ?? UUID().uuidString),
                    group: nil,
                    questions: [question]
                ))
            }
        }
        return result
    }

    var currentUnit: QuestionUnit? { units.indices.contains(currentIndex) ? units[currentIndex] : nil }
    var currentQuestion: Question? { currentUnit?.questions.first }
    var hasPrev: Bool { currentIndex > 0 }
    var hasNext: Bool { currentIndex < units.count - 1 }
    var currentScore: Double { (currentUnit?.questions ?? []).reduce(0) { $0 + ($1.score ?? 0) } }
    var answeredCount: Int { units.filter(unitAnswered).count }
    var savedCount: Int {
        units.filter { unit in unit.questions.allSatisfy { saveStatus[$0.paperQuestionId ?? ""] == "saved" } }.count
    }
    var progressPercent: Int {
        units.isEmpty ? 0 : Int((Double(answeredCount) / Double(units.count) * 100).rounded())
    }

    var watermarkText: String {
        let display = TokenStore.readUser()?.displayName ?? "考生"
        let date = DateFormatter.localizedString(from: Date(), dateStyle: .short, timeStyle: .none)
        return "\(display) · \(deviceId.suffix(6)) · \(date)"
    }

    @MainActor
    func load() async {
        state = .loading
        do {
            let data = try await repository.startExam(examId: examId)
            apply(data)
            if data.status == "SUBMITTED" || data.status == "GRADED" {
                submittedAttemptId = data.attemptId
                return
            }
            state = .success(data)
            startTimers()
            reportEvent("FOCUS", "exam-loaded")
        } catch {
            state = .failure((error as? ApiError)?.errorDescription ?? "加载考试失败")
        }
    }

    @MainActor
    func loadIfNeeded() async {
        if case .idle = state { await load() }
        else if case .loading = state { await load() }
    }

    private func apply(_ data: AttemptState) {
        var ans: [String: LocalAnswer] = [:]
        var fills: [String: [String]] = [:]
        for q in data.questions ?? [] {
            let id = q.paperQuestionId ?? ""
            ans[id] = LocalAnswer()
            if QuestionKit.resolvedType(q) == "FILL" {
                fills[id] = Array(repeating: "", count: max(q.blanks ?? 1, 1))
            }
        }
        for a in data.answers ?? [] {
            let id = a.paperQuestionId ?? ""
            ans[id] = LocalAnswer(answerJson: a.answerJson, answerText: a.answerText ?? "", flagged: a.flagged ?? false)
            if let q = (data.questions ?? []).first(where: { $0.paperQuestionId == id }),
               QuestionKit.resolvedType(q) == "FILL" {
                fills[id] = parseArray(a.answerJson, length: max(q.blanks ?? 1, 1))
            }
            saveStatus[id] = "saved"
        }
        answers = ans
        fillValues = fills
        antiCheat = data.antiCheat ?? AntiCheatRuntime()
        locked = data.locked == true
        if locked, let until = data.lockedUntil, !until.isEmpty {
            startLockCountdown(until)
        }
        let deadline = Double(data.deadlineEpochMillis ?? "0") ?? 0
        let server = Double(data.serverEpochMillis ?? "0") ?? 0
        let remain = max(Int((deadline - server) / 1000), 0)
        remaining = remain
        localDeadline = Date().addingTimeInterval(TimeInterval(remain))
    }

    private func parseArray(_ value: String?, length: Int) -> [String] {
        var result = Array(repeating: "", count: length)
        guard let value = value, let data = value.data(using: .utf8),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [Any] else { return result }
        for (i, item) in arr.enumerated() where i < length {
            result[i] = String(describing: item)
        }
        return result
    }

    private func encodeArray(_ values: [String]) -> String { QuestionKit.encodeStrings(values) }

    // MARK: - 作答交互

    func answer(of question: Question) -> LocalAnswer {
        answers[question.paperQuestionId ?? ""] ?? LocalAnswer()
    }

    func selectedKeys(_ question: Question) -> [String] {
        QuestionKit.parseStringArray(answer(of: question).answerJson)
    }

    func isSelected(_ question: Question, _ key: String) -> Bool {
        selectedKeys(question).contains(key)
    }

    func isAnswered(_ question: Question) -> Bool {
        let answer = answer(of: question)
        let type = QuestionKit.resolvedType(question)
        if QuestionKit.isAdvanced(type) {
            return QuestionKit.isMeaningful(answer.answerJson, text: answer.answerText)
        }
        if QuestionKit.isEssay(type) { return !answer.answerText.isEmpty }
        if type == "FILL" { return (fillValues[question.paperQuestionId ?? ""] ?? []).contains { !$0.isEmpty } }
        return !selectedKeys(question).isEmpty
    }

    func unitAnswered(_ unit: QuestionUnit) -> Bool {
        unit.questions.allSatisfy { isAnswered($0) }
    }

    func choose(_ question: Question, _ key: String) {
        var keys = selectedKeys(question)
        if QuestionKit.resolvedType(question) == "MULTIPLE" {
            if let i = keys.firstIndex(of: key) { keys.remove(at: i) } else { keys.append(key) }
        } else {
            keys = [key]
        }
        var answer = answer(of: question)
        answer.answerJson = encodeArray(keys)
        update(question, answer)
    }

    func updateFill(_ question: Question, index: Int, value: String) {
        let id = question.paperQuestionId ?? ""
        var list = fillValues[id] ?? Array(repeating: "", count: max(question.blanks ?? 1, 1))
        while list.count <= index { list.append("") }
        list[index] = value
        fillValues[id] = list
        setAnswerJson(question, encodeArray(list))
    }

    func updateEssay(_ question: Question, text: String) {
        setAnswerText(question, text)
    }

    func setAnswerJson(_ question: Question, _ json: String?) {
        var answer = answer(of: question)
        answer.answerJson = json
        update(question, answer)
    }

    func setAnswerText(_ question: Question, _ text: String) {
        var answer = answer(of: question)
        answer.answerText = text
        update(question, answer)
    }

    func toggleFlag(_ question: Question) {
        var answer = answer(of: question)
        answer.flagged.toggle()
        update(question, answer)
    }

    func flagDirty(_ question: Question) {
        queueSave(question)
    }

    private func update(_ question: Question, _ answer: LocalAnswer) {
        answers[question.paperQuestionId ?? ""] = answer
        queueSave(question)
    }

    func jump(to index: Int) {
        guard units.indices.contains(index) else { return }
        currentIndex = index
    }

    func nextUnit() { if hasNext { currentIndex += 1 } }
    func prevUnit() { if hasPrev { currentIndex -= 1 } }

    // MARK: - 防抖保存

    private func queueSave(_ question: Question) {
        let id = question.paperQuestionId ?? ""
        saveStatus[id] = "pending"
        debounceTasks[id]?.cancel()
        debounceTasks[id] = Task { [weak self] in
            try? await Task.sleep(nanoseconds: AppConfig.debounceSaveMs * 1_000_000)
            guard !Task.isCancelled else { return }
            await self?.saveNow(question)
        }
    }

    @MainActor
    private func saveNow(_ question: Question) async {
        guard let attempt = attempt else { return }
        let id = question.paperQuestionId ?? ""
        saveStatus[id] = "saving"
        let answer = answer(of: question)
        do {
            _ = try await repository.saveAnswer(
                attemptId: attempt.attemptId ?? "",
                paperQuestionId: id,
                body: SaveAnswerRequest(answerJson: answer.answerJson, answerText: answer.answerText.isEmpty ? nil : answer.answerText, flagged: answer.flagged)
            )
            saveStatus[id] = "saved"
        } catch {
            saveStatus[id] = "error"
            let message = (error as? ApiError)?.errorDescription ?? ""
            if message.contains("锁定") {
                locked = true
                warningText = message.isEmpty ? "作答已锁定" : message
                Task { await heartbeat() }
            }
        }
    }

    @MainActor
    func flushPending() async {
        debounceTasks.values.forEach { $0.cancel() }
        await flushAll()
    }

    @MainActor
    private func flushAll() async {
        for question in questions where saveStatus[question.paperQuestionId ?? ""] != "saved" {
            await saveNow(question)
        }
    }

    // MARK: - 计时 / 心跳 / 风控

    @MainActor
    private func startTimers() {
        stopTimers()
        countdownTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard let self = self else { return }
                let remain = Int(self.localDeadline.timeIntervalSinceNow)
                self.remaining = max(remain, 0)
                if remain <= 0 && !self.autoSubmitting {
                    self.autoSubmitting = true
                    self.toast = "时间到，已自动交卷"
                    await self.submit(auto: true)
                }
            }
        }
        let interval = UInt64(max(10, antiCheat.heartbeatIntervalSeconds ?? Int(AppConfig.heartbeatSeconds)))
        heartbeatTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: interval * 1_000_000_000)
                guard !Task.isCancelled else { return }
                await self?.heartbeat()
            }
        }
    }

    @MainActor
    private func stopTimers() {
        countdownTask?.cancel(); countdownTask = nil
        heartbeatTask?.cancel(); heartbeatTask = nil
        lockTask?.cancel(); lockTask = nil
    }

    @MainActor
    func heartbeat() async {
        guard let attempt = attempt else { return }
        do {
            let data = try await repository.heartbeat(attemptId: attempt.attemptId ?? "")
            if let remain = data.remainingSeconds {
                remaining = remain
                localDeadline = Date().addingTimeInterval(TimeInterval(remain))
            }
            if var current = state.value {
                current.serverEpochMillis = data.serverEpochMillis ?? current.serverEpochMillis
                current.deadlineEpochMillis = data.deadlineEpochMillis ?? current.deadlineEpochMillis
                state = .success(current)
            }
            applyRisk(
                riskScore: data.riskScore,
                locked: data.locked,
                lockedUntil: data.lockedUntil,
                actions: data.actions,
                warning: data.warning
            )
        } catch {
            if let message = (error as? ApiError)?.errorDescription, message.contains("锁定") {
                locked = true
                warningText = message
            }
        }
    }

    @MainActor
    private func applyRisk(riskScore: Int?, locked: Bool?, lockedUntil: String?, actions: [String]?, warning: String?) {
        if let score = riskScore { self.riskScore = score }
        if let score = riskScore, score >= 20 {
            warningText = warning ?? "检测到异常操作，请遵守考试纪律"
        } else if self.locked == false {
            warningText = ""
        }
        if locked == true {
            self.locked = true
            if let until = lockedUntil, !until.isEmpty { startLockCountdown(until) }
        }
        if let actions = actions, actions.contains("AUTO_SUBMIT") {
            self.locked = true
            warningText = warning ?? "检测到严重违规，系统将自动交卷"
            Task { await submit(auto: true) }
        }
    }

    @MainActor
    private func startLockCountdown(_ until: String) {
        lockTask?.cancel()
        let target = parseDate(until)
        let tick = {
            let remain = max(Int(ceil(target.timeIntervalSinceNow)), 0)
            self.lockRemaining = remain
            if remain <= 0 {
                self.locked = false
                self.lockTask?.cancel()
                self.lockTask = nil
                Task { await self.heartbeat() }
            }
        }
        tick()
        lockTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard let self = self else { return }
                tick()
            }
        }
    }

    private func parseDate(_ value: String) -> Date {
        if let millis = Double(value), millis > 0 {
            return Date(timeIntervalSince1970: millis / 1000)
        }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: value) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: value) ?? Date()
    }

    // MARK: - 交卷

    @Published var pendingConfirm = false

    func askSubmit() { toast = nil; pendingConfirm = true }

    @MainActor
    func submit(auto: Bool) async {
        guard let attempt = attempt, !submitting else { return }
        submitting = true
        defer { submitting = false }
        debounceTasks.values.forEach { $0.cancel() }
        await flushAll()
        do {
            _ = try await repository.submit(attemptId: attempt.attemptId ?? "")
            stopTimers()
            submittedAttemptId = attempt.attemptId
            toast = auto ? "时间到，已自动交卷" : "交卷成功"
        } catch {
            autoSubmitting = false
            toast = "交卷失败，请重试"
        }
    }

    // MARK: - 行为事件

    @MainActor
    func reportEvent(_ type: String, _ detail: String) {
        guard let attempt = attempt else { return }
        let now = Date()
        if let last = lastEvent[type], now.timeIntervalSince(last) * 1000 < Double(AppConfig.eventThrottleMs) { return }
        lastEvent[type] = now
        let body = EventRequest(
            eventType: type,
            clientTime: String(Int(now.timeIntervalSince1970 * 1000)),
            detail: detail,
            severity: severityOf(type),
            source: AppConfig.clientType,
            deviceId: deviceId
        )
        Task { [weak self] in
            guard let self = self else { return }
            if let ack = try? await self.repository.reportEvent(attemptId: attempt.attemptId ?? "", body: body) {
                await MainActor.run {
                    self.applyRisk(
                        riskScore: ack.riskScore,
                        locked: ack.locked,
                        lockedUntil: ack.lockedUntil,
                        actions: ack.actions,
                        warning: ack.warning
                    )
                }
            }
        }
    }

    private func severityOf(_ type: String) -> String {
        let high = ["SCREENSHOT", "DEVTOOLS_OPEN", "FACE_MISSING", "FACE_MISMATCH", "DEVICE_CHANGE"]
        let medium = ["APP_SWITCH", "FULLSCREEN_EXIT", "COPY", "PASTE", "CUT", "HEARTBEAT_MISS", "NETWORK_LOST"]
        if high.contains(type) { return "HIGH" }
        if medium.contains(type) { return "MEDIUM" }
        return "LOW"
    }

    deinit {
        countdownTask?.cancel()
        heartbeatTask?.cancel()
        lockTask?.cancel()
        debounceTasks.values.forEach { $0.cancel() }
    }
}
