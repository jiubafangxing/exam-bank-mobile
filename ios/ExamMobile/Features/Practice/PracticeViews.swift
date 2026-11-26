import SwiftUI

private struct PracticeSourceOption: Identifiable {
    let value: String
    let label: String
    var id: String { value }
}

// MARK: - 练习列表

struct PracticeListView: View {
    @EnvironmentObject var env: AppEnvironment

    @State private var sets: [PracticeSet] = []
    @State private var loading = true
    @State private var errorText = ""
    @State private var keyword = ""
    @State private var toast: String?

    @State private var passwordDialog = false
    @State private var passwordValue = ""
    @State private var pendingSet: PracticeSet?
    @State private var showPointsConfirm = false
    @State private var pointsSet: PracticeSet?

    @State private var goTaking = false
    @State private var goMember = false
    @State private var goPoints = false
    @State private var goStats = false
    @State private var targetRecordId = ""
    @State private var memberBizId = ""

    private var filteredSets: [PracticeSet] {
        let key = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        if key.isEmpty { return sets }
        return sets.filter { $0.displayTitle.contains(key) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 14))
                        .foregroundColor(Tokens.textTertiary)
                    TextField("搜索练习名称", text: $keyword)
                        .font(.system(size: 13))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Tokens.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                if loading {
                    LoadingView()
                } else if !errorText.isEmpty {
                    ErrorBanner(message: errorText)
                } else if filteredSets.isEmpty {
                    EmptyStateView(text: "暂无练习")
                } else {
                    ForEach(filteredSets) { set in
                        setCard(set)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .pageBackground()
        .navigationTitle("在线练习")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("统计") { goStats = true }
                    .font(.system(size: 13))
            }
        }
        .toast($toast)
        .alert("请输入练习密码", isPresented: $passwordDialog) {
            SecureField("请输入练习密码", text: $passwordValue)
            Button("确定") {
                guard let set = pendingSet else { return }
                let password = passwordValue
                pendingSet = nil
                passwordDialog = false
                start(set, password: password, qrToken: "")
            }
            Button("取消", role: .cancel) { pendingSet = nil }
        } message: {
            Text("该练习需要输入密码后才能进入")
        }
        .alert("积分兑换练习", isPresented: $showPointsConfirm) {
            Button("确认进入") {
                if let set = pointsSet { start(set, password: "", qrToken: "") }
                pointsSet = nil
            }
            Button("取消", role: .cancel) { pointsSet = nil }
        } message: {
            Text("本次进入将消耗 \(pointsSet?.pointsCost ?? 0) 积分，完成后还可获得练习奖励积分。是否继续？")
        }
        .navigationDestination(isPresented: $goTaking) {
            PracticeTakingView(recordId: targetRecordId)
        }
        .navigationDestination(isPresented: $goMember) {
            MemberView(pendingBizType: "PRACTICE", pendingBizId: memberBizId)
        }
        .navigationDestination(isPresented: $goPoints) {
            PointsCenterView()
        }
        .navigationDestination(isPresented: $goStats) {
            PracticeStatsView()
        }
        .task { await load() }
    }

    private func setCard(_ set: PracticeSet) -> some View {
        SectionCard(padding: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top, spacing: 10) {
                    Text(set.displayTitle)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(Tokens.textPrimary)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                    TagPill(
                        text: set.isUnlocked ? "开始练习" : (set.lockReason ?? "未开放"),
                        fg: set.isUnlocked ? Tokens.success : Tokens.warning,
                        bg: set.isUnlocked ? Tokens.successSoft : Tokens.warningSoft
                    )
                }
                Text(set.description?.isEmpty == false ? set.description! : "完成练习即可自动判分并收录错题")
                    .font(.system(size: 12))
                    .foregroundColor(Tokens.textSecondary)
                    .lineLimit(2)
                HStack(spacing: 10) {
                    TagPill(text: accessText(set.accessMode), fg: Tokens.primary, bg: Tokens.primarySoft)
                    Text(modeText(set.mode))
                    Text("\(set.questionCount ?? 0) 题")
                    if let duration = set.durationSeconds, duration > 0 {
                        Text("限时 \(max(1, Int((Double(duration) / 60).rounded()))) 分钟")
                    }
                    if let points = set.pointsCost, points > 0 { Text("需 \(points) 积分") }
                    if let price = set.price, price > 0 { Text("￥\(Formatters.scoreText(price))") }
                }
                .font(.system(size: 12))
                .foregroundColor(Tokens.textSecondary)
            }
            .contentShape(Rectangle())
            .onTapGesture { open(set) }
        }
    }

    private func load() async {
        loading = true
        errorText = ""
        do {
            sets = try await env.repository.practiceSets()
        } catch {
            errorText = (error as? ApiError)?.errorDescription ?? "加载失败"
        }
        loading = false
    }

    private func open(_ set: PracticeSet) {
        let mode = (set.accessMode ?? "NORMAL").uppercased()
        if !set.isUnlocked {
            let reason = set.lockReason ?? ""
            switch mode {
            case "PASSWORD":
                pendingSet = set
                passwordValue = ""
                passwordDialog = true
                return
            case "PAID":
                toast = reason.isEmpty ? "请先购买该练习" : reason
                memberBizId = set.id ?? ""
                goMember = true
                return
            case "POINTS":
                toast = reason.isEmpty ? "积分不足，请先获取积分" : reason
                goPoints = true
                return
            case "VIP":
                toast = reason.isEmpty ? "该练习需要会员等级" : reason
                memberBizId = ""
                goMember = true
                return
            case "QRCODE":
                toast = "请扫描老师提供的练习二维码进入"
                return
            default:
                toast = reason.isEmpty ? "该练习需要先满足进入条件" : reason
                return
            }
        }
        if mode == "POINTS" {
            pointsSet = set
            showPointsConfirm = true
            return
        }
        start(set, password: "", qrToken: "")
    }

    private func start(_ set: PracticeSet, password: String, qrToken: String) {
        guard let setId = set.id, !setId.isEmpty else { return }
        Task { @MainActor in
            do {
                let record = try await env.repository.practiceStart(setId: setId, password: password.isEmpty ? nil : password, qrToken: qrToken.isEmpty ? nil : qrToken)
                guard let recordId = record.recordId, !recordId.isEmpty else {
                    toast = "未能获取练习记录，请重试"
                    return
                }
                targetRecordId = recordId
                toast = "已进入练习"
                goTaking = true
            } catch {
                toast = (error as? ApiError)?.errorDescription ?? "操作失败"
            }
        }
    }

    private func modeText(_ mode: String?) -> String {
        switch (mode ?? "").uppercased() {
        case "FIXED": return "固定题目"
        case "RANDOM": return "随机抽题"
        case "SHUFFLE": return "题目乱序"
        default: return "固定题目"
        }
    }

    private func accessText(_ mode: String?) -> String {
        switch (mode ?? "NORMAL").uppercased() {
        case "NORMAL": return "普通练习"
        case "FIXED": return "指定学员"
        case "CLASS": return "年级/班级"
        case "PAID": return "付费练习"
        case "PASSWORD": return "密码进入"
        case "VIP": return "会员专享"
        case "POINTS": return "积分兑换"
        case "QRCODE": return "扫码进入"
        default: return "普通练习"
        }
    }
}

// MARK: - 练习统计

struct PracticeStatsView: View {
    @EnvironmentObject var env: AppEnvironment

    var body: some View {
        RemoteContent(loader: { try await env.repository.practiceStatistics() }) { stats in
            let summary = stats.summary
            let rate = summary?.correctRate ?? (stats.averageAccuracy.map { $0 * 100 } ?? 0)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        StatTile(label: "正确率", value: "\(Formatters.scoreText(rate))%", tint: Tokens.primary, bg: Tokens.primarySoft)
                        StatTile(label: "练习次数", value: "\(summary?.totalRecords ?? stats.totalRecords ?? 0)", tint: Tokens.accent, bg: Tokens.accentSoft)
                        StatTile(label: "答题数", value: "\(summary?.totalAnswered ?? stats.totalQuestions ?? 0)", tint: Tokens.success, bg: Tokens.successSoft)
                        StatTile(label: "错题数", value: "\(summary?.wrongQuestions ?? 0)", tint: Tokens.danger, bg: Tokens.dangerSoft)
                    }
                    SectionHeader(title: "最近趋势")
                    if let trend = stats.trend, !trend.isEmpty {
                        SectionCard {
                            ForEach(trend) { point in
                                HStack {
                                    Text(formatTime(point.time)).font(.system(size: 13)).foregroundColor(Tokens.textSecondary)
                                    Spacer()
                                    Text("\(Formatters.scoreText(point.correctRate))%").font(.system(size: 14, weight: .semibold)).foregroundColor(Tokens.primary)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    } else {
                        EmptyStateView(text: "暂无练习记录")
                    }
                    SectionHeader(title: "错题分布")
                    if let distribution = stats.wrongDistribution, !distribution.isEmpty {
                        SectionCard {
                            ForEach(distribution) { item in
                                HStack {
                                    Text(item.courseName ?? item.courseId ?? "").font(.system(size: 13)).foregroundColor(Tokens.textSecondary)
                                    Spacer()
                                    Text("\(item.wrongCount ?? 0) 题").font(.system(size: 14, weight: .semibold)).foregroundColor(Tokens.primary)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    } else {
                        EmptyStateView(text: "暂无错题分布")
                    }
                    SectionHeader(title: "知识点薄弱项")
                    if let weak = stats.weakPoints, !weak.isEmpty {
                        SectionCard {
                            ForEach(weak) { item in
                                HStack {
                                    Text(item.kpName ?? item.kpId ?? "").font(.system(size: 13)).foregroundColor(Tokens.textSecondary)
                                    Spacer()
                                    Text("\(item.wrongCount ?? 0) 次").font(.system(size: 14, weight: .semibold)).foregroundColor(Tokens.warning)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    } else {
                        EmptyStateView(text: "暂无明显薄弱项")
                    }
                }
                .padding(16)
            }
        }
        .pageBackground()
        .navigationTitle("练习统计")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func formatTime(_ value: String?) -> String {
        guard let value = value, !value.isEmpty else { return "-" }
        return value.replacingOccurrences(of: "T", with: " ").prefix(16).description
    }
}

// MARK: - 练习作答

struct PracticeTakingView: View {
    @EnvironmentObject var env: AppEnvironment
    let recordId: String

    @State private var record: PracticeRecord?
    @State private var questions: [Question] = []
    @State private var savedAnswers: [String: String] = [:]
    @State private var index = 0
    @State private var loading = true
    @State private var errorText = ""
    @State private var submitting = false
    @State private var verdict: PracticeVerdict?
    @State private var choiceKeys: [String] = []
    @State private var blankInputs: [String] = []
    @State private var essayAnswer = ""
    @State private var interactionJson: String?
    @State private var interactionText = ""
    @State private var doneVisible = false
    @State private var toast: String?
    @Environment(\.dismiss) private var dismiss

    init(recordId: String) {
        self.recordId = recordId
    }

    private var current: Question? { questions.indices.contains(index) ? questions[index] : nil }
    private var answeredCount: Int { savedAnswers.count }
    private var questionTotal: Int { record?.questionCount ?? questions.count }
    private var progressPercent: Int {
        let total = max(questionTotal, 1)
        return min(100, Int(Double(answeredCount) / Double(total) * 100))
    }

    var body: some View {
        Group {
            if loading {
                LoadingView()
            } else if !errorText.isEmpty {
                VStack(spacing: 12) {
                    ErrorBanner(message: errorText)
                    SecondaryButton(title: "重试") { Task { await load() } }
                }
                .padding(16)
            } else if let current = current {
                content(current)
            } else {
                EmptyStateView(text: "本题暂无内容")
            }
        }
        .pageBackground()
        .navigationTitle(record?.title?.isEmpty == false ? record!.title! : "在线练习")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("退出") { doneVisible = true }
                    .font(.system(size: 13))
            }
        }
        .toast($toast)
        .alert("练习进度", isPresented: $doneVisible) {
            Button("结束并退出") { finishAndExit() }
            Button("继续练习", role: .cancel) {}
        } message: {
            Text("已作答 \(answeredCount)/\(questionTotal) 题\n正确 \(record?.correctCount ?? 0) 题 · 错误 \(record?.wrongCount ?? 0) 题\n结束后错题会自动收录到错题集")
        }
        .task { await load() }
    }

    private func content(_ current: Question) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                SectionCard(padding: 14) {
                    HStack {
                        Text("\(record?.title ?? record?.setName ?? "练习") · 第 \(record?.attemptNo ?? 1) 次")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Tokens.textPrimary)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        Text("已答 \(answeredCount)/\(questionTotal)")
                            .font(.system(size: 12))
                            .foregroundColor(Tokens.textSecondary)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Tokens.surfaceAlt)
                            Capsule().fill(Tokens.primaryGradient).frame(width: geo.size.width * CGFloat(progressPercent) / 100)
                        }
                    }
                    .frame(height: 6)
                    .padding(.vertical, 8)
                    HStack(spacing: 14) {
                        Text("对 \(record?.correctCount ?? 0)")
                        Text("错 \(record?.wrongCount ?? 0)")
                        Text("共 \(questions.count) 题")
                    }
                    .font(.system(size: 12))
                    .foregroundColor(Tokens.textSecondary)
                }

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 8), spacing: 8) {
                    ForEach(Array(questions.enumerated()), id: \.offset) { i, question in
                        Button { goTo(i) } label: {
                            Text("\(i + 1)")
                                .font(.system(size: 13, weight: i == index ? .semibold : .regular))
                                .foregroundColor(i == index ? Tokens.primary : Tokens.textSecondary)
                                .frame(maxWidth: .infinity, minHeight: 32)
                                .background(i == index ? Tokens.primarySoft : Tokens.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(savedAnswers[question.questionId ?? question.paperQuestionId ?? ""] != nil ? Tokens.success.opacity(0.6) : Tokens.border, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                questionCard(current)

                VStack(spacing: 10) {
                    PrimaryButton(title: submitting ? "提交中…" : "提交本题", loading: submitting, enabled: !verdictShown) {
                        submitCurrent(current)
                    }
                    HStack(spacing: 8) {
                        SecondaryButton(title: "上一题", enabled: index > 0) { goTo(index - 1) }
                        SecondaryButton(title: "下一题", enabled: index < questions.count - 1) { goTo(index + 1) }
                        SecondaryButton(title: "进入下一题") { next() }
                    }
                    Button("结束练习") { doneVisible = true }
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(Tokens.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Tokens.surface)
                        .clipShape(Capsule())
                }
                .padding(.bottom, 20)
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
        }
    }

    private func questionCard(_ current: Question) -> some View {
        let type = typeOf(current)
        SectionCard(padding: 14) {
            HStack {
                TagPill(text: practiceTypeText(type), fg: Tokens.primary, bg: Tokens.primarySoft)
                Spacer(minLength: 0)
                Text("第 \(index + 1) 题 / 共 \(questions.count) 题")
                    .font(.system(size: 12))
                    .foregroundColor(Tokens.textSecondary)
            }
            RichText(content: current.stem, fontSize: 16)
                .padding(.top, 10)
            answerArea(current, type: type)
                .padding(.top, 12)
            if let verdict = verdict {
                verdictView(verdict, current: current)
                    .padding(.top, 12)
            }
        }
    }

    @ViewBuilder
    private func answerArea(_ current: Question, type: String) -> some View {
        if QuestionKit.isChoice(type) {
            VStack(spacing: 10) {
                ForEach(current.options ?? [], id: \.key) { option in
                    let key = option.key ?? ""
                    let isSelected = choiceKeys.contains(key)
                    let expected = (verdict?.expectedKeys ?? []).map { $0.uppercased() }
                    let showCorrect = verdict != nil && expected.contains(key.uppercased())
                    Button {
                        pick(current, key: key, type: type)
                    } label: {
                        HStack(spacing: 10) {
                            Text(key)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(showCorrect || isSelected ? .white : Tokens.textSecondary)
                                .frame(width: 26, height: 26)
                                .background(showCorrect ? Tokens.success : (isSelected ? Tokens.primary : Tokens.surfaceAlt))
                                .clipShape(Circle())
                            HtmlText(content: option.text ?? option.content, fontSize: 15)
                            Spacer(minLength: 0)
                            if showCorrect {
                                Text("正确答案").font(.system(size: 10)).foregroundColor(Tokens.success)
                            }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(showCorrect ? Tokens.successSoft : (isSelected ? Tokens.primarySoft : Tokens.surface))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(showCorrect ? Tokens.success : (isSelected ? Tokens.primary : Tokens.border), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .disabled(verdict != nil)
                }
            }
        } else if QuestionKit.isAdvanced(type) && type != "COMPOSITE" {
            QuestionInteractionView(
                question: current,
                answerJson: $interactionJson,
                answerText: $interactionText,
                onChange: {}
            )
            .id(current.questionId ?? current.paperQuestionId ?? UUID().uuidString)
            .disabled(verdict != nil)
        } else if QuestionKit.isEssay(type) || type == "COMPOSITE" {
            TextEditor(text: $essayAnswer)
                .frame(minHeight: 140)
                .padding(6)
                .background(Tokens.surfaceAlt)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .disabled(verdict != nil)
        } else {
            let count = max(current.blanks ?? 1, 1)
            VStack(spacing: 10) {
                ForEach(0..<count, id: \.self) { i in
                    HStack(spacing: 10) {
                        Text("第 \(i + 1) 空")
                            .font(.system(size: 13))
                            .foregroundColor(Tokens.textSecondary)
                            .frame(width: 60, alignment: .leading)
                        TextField("请输入答案", text: Binding(
                            get: { blankInputs.indices.contains(i) ? blankInputs[i] : "" },
                            set: { value in
                                while blankInputs.count <= i { blankInputs.append("") }
                                blankInputs[i] = value
                            }
                        ))
                        .textFieldStyle(.roundedBorder)
                        .disabled(verdict != nil)
                    }
                }
            }
        }
    }

    private func verdictView(_ verdict: PracticeVerdict, current: Question) -> some View {
        let correct = verdict.correct
        let color = correct == nil ? Tokens.primary : (correct == true ? Tokens.success : Tokens.danger)
        let bg = correct == nil ? Tokens.primarySoft : (correct == true ? Tokens.successSoft : Tokens.dangerSoft)
        let expected = verdict.expectedText ?? (verdict.expected ?? []).joined(separator: " | ")
        return VStack(alignment: .leading, spacing: 6) {
            Text(correct == nil ? "已提交，主观题不自动判分" : (correct == true ? "回答正确" : "回答错误"))
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(color)
            if correct == false, !expected.isEmpty {
                Text("正确答案：\(expected)")
                    .font(.system(size: 13))
                    .foregroundColor(Tokens.success)
            }
            if let analysis = verdict.analysis, !analysis.isEmpty {
                RichText(content: analysis, fontSize: 13)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(bg)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var verdictShown: Bool { verdict != nil }

    private func typeOf(_ question: Question?) -> String {
        QuestionKit.resolvedType(question ?? Question(paperQuestionId: nil, questionId: nil, type: nil, typeCode: nil, stem: nil, score: nil, sortNo: nil, options: nil, blanks: nil, interactionType: nil, interaction: nil, group: nil))
    }

    private func pick(_ current: Question, key: String, type: String) {
        guard verdict == nil, !key.isEmpty else { return }
        if type == "MULTIPLE" {
            if let i = choiceKeys.firstIndex(of: key) { choiceKeys.remove(at: i) } else { choiceKeys.append(key) }
        } else {
            choiceKeys = [key]
        }
    }

    private func answerPayload(_ current: Question) -> String? {
        let type = typeOf(current)
        if QuestionKit.isChoice(type) {
            guard !choiceKeys.isEmpty else { return nil }
            return type == "MULTIPLE" ? QuestionKit.encodeStrings(choiceKeys) : choiceKeys[0]
        }
        if QuestionKit.isAdvanced(type) && type != "COMPOSITE" {
            if let json = interactionJson, !json.isEmpty, json != "null" { return json }
            return interactionText.isEmpty ? nil : interactionText
        }
        if QuestionKit.isEssay(type) || type == "COMPOSITE" {
            return essayAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : essayAnswer
        }
        if type == "FILL" {
            let values = blankInputs.map { $0 }
            return values.contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } ? QuestionKit.encodeStrings(values) : nil
        }
        return nil
    }

    private func submitCurrent(_ current: Question) {
        guard !submitting, verdict == nil else { return }
        guard let payload = answerPayload(current) else {
            toast = "请先作答本题"
            return
        }
        let questionId = current.questionId ?? current.paperQuestionId ?? ""
        submitting = true
        Task { @MainActor in
            do {
                let outcome = try await env.repository.practiceAnswer(
                    recordId: recordId,
                    body: PracticeAnswerRequest(questionId: questionId, answerJson: payload, elapsedMs: 0)
                )
                savedAnswers[questionId] = payload
                let expected = outcome.expected ?? []
                verdict = PracticeVerdict(
                    correct: outcome.correct,
                    expectedText: outcome.correct == false && !expected.isEmpty ? expected.joined(separator: " | ") : nil,
                    expected: outcome.expected,
                    expectedKeys: outcome.correct == false && QuestionKit.isChoice(typeOf(current)) ? expected.map { $0.uppercased() } : [],
                    analysis: outcome.analysis,
                    answeredCount: outcome.answeredCount,
                    correctCount: outcome.correctCount,
                    wrongCount: outcome.wrongCount,
                    awardedPoints: outcome.awardedPoints
                )
                if var rec = record {
                    rec.answeredCount = outcome.answeredCount ?? savedAnswers.count
                    rec.correctCount = outcome.correctCount ?? rec.correctCount
                    rec.wrongCount = outcome.wrongCount ?? rec.wrongCount
                    record = rec
                }
                if index >= questions.count - 1 && savedAnswers.count >= questions.count {
                    doneVisible = true
                }
            } catch {
                toast = (error as? ApiError)?.errorDescription ?? "提交失败"
            }
            submitting = false
        }
    }

    private func load() async {
        loading = true
        errorText = ""
        do {
            let state = try await env.repository.practiceState(recordId: recordId)
            record = state
            questions = state.questions ?? (state.question.map { [$0] } ?? [])
            var saved: [String: String] = [:]
            for answer in state.answers ?? [] {
                if let key = answer.questionId ?? answer.paperQuestionId {
                    saved[key] = answer.answerJson ?? "null"
                }
            }
            savedAnswers = saved
            index = firstUnanswered()
            restoreCurrent()
        } catch {
            errorText = (error as? ApiError)?.errorDescription ?? "加载失败"
        }
        loading = false
    }

    private func firstUnanswered() -> Int {
        for i in questions.indices {
            let id = questions[i].questionId ?? questions[i].paperQuestionId ?? ""
            if savedAnswers[id] == nil { return i }
        }
        return 0
    }

    private func restoreCurrent() {
        guard let q = current else { return }
        let id = q.questionId ?? q.paperQuestionId ?? ""
        let saved = savedAnswers[id]
        choiceKeys = []
        blankInputs = []
        essayAnswer = ""
        interactionJson = nil
        interactionText = ""
        let type = typeOf(q)
        if QuestionKit.isChoice(type) {
            let parsed = JSONValue.parse(saved)
            if let list = parsed?.arrayValue {
                choiceKeys = list.compactMap { $0.stringValue }
            } else if let single = parsed?.stringValue {
                choiceKeys = [single]
            }
        } else if QuestionKit.isEssay(type) || type == "COMPOSITE" {
            essayAnswer = saved ?? ""
        } else if QuestionKit.isAdvanced(type) {
            interactionJson = saved
            interactionText = ""
        } else {
            let parsed = JSONValue.parse(saved)
            blankInputs = parsed?.arrayValue?.map { $0.stringValue ?? "" } ?? []
        }
    }

    private func goTo(_ target: Int) {
        guard questions.indices.contains(target) else { return }
        verdict = nil
        index = target
        restoreCurrent()
    }

    private func next() {
        verdict = nil
        if index >= questions.count - 1 {
            doneVisible = true
            return
        }
        index += 1
        restoreCurrent()
    }

    private func finishAndExit() {
        Task { @MainActor in
            do {
                let result = try await env.repository.practiceFinish(recordId: recordId)
                let awarded = (result as? [String: Any])?["awardedPoints"] as? Int ?? 0
                toast = awarded > 0 ? "练习完成，获得 \(awarded) 积分" : "练习已完成，错题已收录"
                dismiss()
            } catch {
                toast = (error as? ApiError)?.errorDescription ?? "完成失败"
            }
        }
    }

    private func practiceTypeText(_ code: String) -> String {
        switch code {
        case "SINGLE": return "单选"
        case "MULTIPLE": return "多选"
        case "JUDGE": return "判断"
        case "FILL": return "填空"
        case "ESSAY": return "主观"
        case "TRANSLATION": return "翻译"
        case "ORDER": return "排序"
        case "MATCH": return "匹配"
        case "ASSOCIATE": return "关联"
        case "GAP_MATCH": return "拖拽填空"
        case "INLINE_CHOICE": return "文内选择"
        case "HOT_TEXT": return "文中选词"
        case "HOT_SPOT": return "图片热区"
        case "GRAPHIC_ORDER": return "图片排序"
        case "GRAPHIC_ASSOCIATE": return "图片关联"
        case "GRAPHIC_GAP_MATCH": return "图片拖拽"
        case "SELECT_POINT": return "图片选点"
        case "POSITION_OBJECT": return "对象定位"
        case "SLIDER": return "滑块"
        case "UPLOAD": return "文件上传"
        case "DRAWING": return "绘图"
        case "MEDIA": return "音视频"
        case "CUSTOM": return "自定义交互"
        case "PCI": return "可移植自定义"
        case "COMPOSITE": return "复合题"
        default: return "题目"
        }
    }
}

// MARK: - 错题集

struct WrongView: View {
    @EnvironmentObject var env: AppEnvironment

    @State private var source = ""
    @State private var reviewOnly = false
    @State private var expanded: Set<String> = []
    @State private var reload = 0
    @State private var toast: String?

    private let sourceOptions: [PracticeSourceOption] = [
        PracticeSourceOption(value: "", label: "全部"),
        PracticeSourceOption(value: "EXAM", label: "考试"),
        PracticeSourceOption(value: "PRACTICE", label: "练习")
    ]

    private var listKey: String { "\(source)|\(reviewOnly)|\(reload)" }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                ForEach(sourceOptions) { option in
                    Button(option.label) { source = option.value; reload += 1 }
                        .font(.system(size: 13, weight: source == option.value ? .semibold : .regular))
                        .foregroundColor(source == option.value ? Tokens.primary : Tokens.textSecondary)
                }
                Spacer(minLength: 0)
                SmallAction(text: reviewOnly ? "看全部" : "只看待复习") {
                    reviewOnly.toggle()
                    reload += 1
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            RemoteContent(
                loader: {
                    try await env.repository.wrongQuestions(
                        sourceType: source.isEmpty ? nil : source,
                        includeMastered: reviewOnly ? false : nil
                    )
                },
                emptyCheck: { $0.isEmpty },
                emptyText: "太棒了，暂无错题"
            ) { list in
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(list) { wrong in
                            wrongCard(wrong)
                        }
                    }
                    .padding(16)
                }
            }
            .id(listKey)
        }
        .pageBackground()
        .navigationTitle("我的错题集")
        .navigationBarTitleDisplayMode(.inline)
        .toast($toast)
    }

    private func wrongCard(_ wrong: WrongQuestion) -> some View {
        let question = pseudoQuestion(wrong)
        let type = QuestionKit.resolvedType(question)
        let isExpanded = expanded.contains(wrong.id ?? "")
        return SectionCard(padding: 14) {
            HStack(spacing: 6) {
                TagPill(text: "\(wrong.wrongCount ?? 0) 次错误", fg: Tokens.danger, bg: Tokens.dangerSoft)
                TagPill(text: QuestionKit.typeText(type), fg: Tokens.primary, bg: Tokens.primarySoft)
                TagPill(
                    text: wrong.mastered == true ? "已掌握" : "待复习",
                    fg: wrong.mastered == true ? Tokens.success : Tokens.warning,
                    bg: wrong.mastered == true ? Tokens.successSoft : Tokens.warningSoft
                )
                Spacer(minLength: 0)
                Text(formatDateTime(wrong.lastWrongAt))
                    .font(.system(size: 11))
                    .foregroundColor(Tokens.textTertiary)
            }

            if let group = wrong.group, let material = group.material, !material.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    if let title = group.title, !title.isEmpty {
                        Text(title).font(.system(size: 15, weight: .semibold))
                    }
                    RichText(content: material, fontSize: 15)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Tokens.surfaceAlt.opacity(0.7))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .padding(.top, 8)
            }

            Button {
                let key = wrong.id ?? ""
                if expanded.contains(key) { expanded.remove(key) } else { expanded.insert(key) }
            } label: {
                HStack(alignment: .top, spacing: 8) {
                    RichText(content: wrong.stem, fontSize: 15)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Tokens.textTertiary)
                }
                .padding(.top, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if let options = wrong.options, !options.isEmpty {
                VStack(spacing: 6) {
                    ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                        optionRow(option)
                    }
                }
                .padding(.top, 10)
            }

            if let image = wrong.interaction?["imageUrl"]?.stringValue, let url = URL(string: image) {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFit()
                } placeholder: {
                    Tokens.surfaceAlt.frame(height: 120)
                }
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .padding(.top, 10)
            } else {
                let items = QuestionKit.interactionItems(question)
                if !items.isEmpty {
                    VStack(spacing: 6) {
                        ForEach(items, id: \.key) { item in
                            HStack(alignment: .top, spacing: 8) {
                                Text(item.key)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Tokens.textSecondary)
                                    .frame(width: 24, alignment: .leading)
                                HtmlText(content: item.content, fontSize: 14)
                                Spacer(minLength: 0)
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Tokens.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Tokens.border, lineWidth: 1))
                        }
                    }
                    .padding(.top, 10)
                }
            }

            if isExpanded {
                let display = wrong.displayAnswer ?? QuestionKit.formatInteractionAnswer(question, raw: wrong.expectedText)
                let answer = display.isEmpty ? (wrong.answerText ?? wrong.expectedText ?? "-") : display
                Text("答案：\(answer)")
                    .font(.system(size: 13))
                    .foregroundColor(Tokens.textPrimary)
                    .padding(.top, 10)
                VStack(alignment: .leading, spacing: 4) {
                    Text("解析")
                        .font(.system(size: 11))
                        .foregroundColor(Tokens.textSecondary)
                    RichText(content: wrong.analysis?.isEmpty == false ? wrong.analysis! : "（无解析）", fontSize: 13)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Tokens.surfaceAlt.opacity(0.6))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .padding(.top, 10)
            }

            HStack {
                SmallAction(
                    text: wrong.mastered == true ? "标记待复习" : "我已掌握",
                    color: wrong.mastered == true ? Tokens.textSecondary : Tokens.success
                ) {
                    toggleMaster(wrong)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 10)
        }
    }

    private func optionRow(_ option: WrongOption) -> some View {
        let correct = option.correct == true
        return HStack(alignment: .top, spacing: 9) {
            Text(option.key ?? "")
                .font(.system(size: 11))
                .foregroundColor(correct ? .white : Tokens.textSecondary)
                .frame(width: 24, height: 24)
                .background(correct ? Tokens.success : Tokens.surfaceAlt)
                .clipShape(Circle())
            HtmlText(content: option.text ?? option.content, fontSize: 14)
            Spacer(minLength: 0)
            if correct {
                Text("正确答案").font(.system(size: 11)).foregroundColor(Tokens.success)
            }
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(correct ? Tokens.successSoft : Tokens.surface)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(correct ? Tokens.success : Tokens.border, lineWidth: 1))
    }

    private func pseudoQuestion(_ wrong: WrongQuestion) -> Question {
        Question(
            paperQuestionId: wrong.id,
            questionId: wrong.questionId,
            type: wrong.typeCode ?? wrong.questionType,
            typeCode: wrong.typeCode ?? wrong.questionType,
            stem: wrong.stem,
            score: nil,
            sortNo: nil,
            options: wrong.options?.map { ExamOption(key: $0.key, text: $0.text, content: $0.content) },
            blanks: nil,
            interactionType: wrong.interactionType,
            interaction: wrong.interaction,
            group: wrong.group
        )
    }

    private func toggleMaster(_ wrong: WrongQuestion) {
        guard let id = wrong.id, !id.isEmpty else { return }
        Task { @MainActor in
            do {
                if wrong.mastered == true {
                    _ = try await env.repository.unmasterWrong(id)
                    toast = "已标记为待复习"
                } else {
                    _ = try await env.repository.masterWrong(id)
                    toast = "已标记掌握"
                }
                reload += 1
            } catch {
                toast = (error as? ApiError)?.errorDescription ?? "操作失败"
            }
        }
    }

    private func formatDateTime(_ value: String?) -> String {
        guard let value = value, !value.isEmpty else { return "-" }
        return value.replacingOccurrences(of: "T", with: " ").prefix(16).description
    }
}
