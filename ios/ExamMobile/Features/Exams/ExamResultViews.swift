import SwiftUI

struct ResultView: View {
    @EnvironmentObject var env: AppEnvironment
    let attemptId: String
    let repository: CandidateRepository
    @Environment(\.dismiss) private var dismiss

    init(attemptId: String, repository: CandidateRepository) {
        self.attemptId = attemptId
        self.repository = repository
    }

    var body: some View {
        RemoteContent(loader: { try await repository.result(attemptId: attemptId) }) { result in
            ResultContent(result: result, attemptId: attemptId)
        }
        .pageBackground()
        .navigationTitle("考试成绩")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("返回") {
                    env.selectedTab = .home
                    dismiss()
                }
                .font(.system(size: 13))
            }
        }
    }
}

private struct ResultContent: View {
    let result: SubmitResult
    let attemptId: String
    @State private var appealVisible = false
    @State private var toast: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                SectionCard {
                    VStack(spacing: 10) {
                        let total = (result.objectiveTotal ?? 0) + (result.subjectiveTotal ?? 0)
                        let score = result.totalScore ?? 0
                        let fraction = total <= 0 ? 0 : min(max(score / total, 0), 1)
                        ZStack {
                            Circle()
                                .stroke(Tokens.primarySoft, lineWidth: 11)
                            Circle()
                                .trim(from: 0, to: CGFloat(fraction))
                                .stroke(Tokens.primaryGradient, style: StrokeStyle(lineWidth: 11, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                            VStack(spacing: 0) {
                                Text(Formatters.scoreText(result.totalScore))
                                    .font(.system(size: 46, weight: .bold))
                                    .foregroundColor(Tokens.primaryDark)
                                Text("总分")
                                    .font(.system(size: 12))
                                    .foregroundColor(Tokens.textSecondary)
                            }
                        }
                        .frame(width: 150, height: 150)

                        Text(result.isPassed == nil ? "待主观题阅卷" : (result.isPassed == true ? "考试通过" : "未通过"))
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(Tokens.primaryDark)
                        Text("满分 \(Formatters.scoreText(total))")
                            .font(.system(size: 13))
                            .foregroundColor(Tokens.textSecondary)
                    }
                    .frame(maxWidth: .infinity)

                    DividerLine().padding(.vertical, 16)

                    KeyValueRow(label: "客观题", value: "\(Formatters.scoreText(result.objectiveScore)) / \(Formatters.scoreText(result.objectiveTotal))")
                    KeyValueRow(label: "主观题", value: "\(Formatters.scoreText(result.subjectiveScore)) / \(Formatters.scoreText(result.subjectiveTotal))")
                    KeyValueRow(label: "正确", value: "\(result.correctCount ?? 0)")
                    KeyValueRow(label: "错误", value: "\(result.wrongCount ?? 0)")
                    KeyValueRow(label: "待阅卷", value: "\(result.pendingCount ?? 0)")
                    KeyValueRow(label: "交卷方式", value: result.auto == true ? "自动交卷" : "手动交卷")
                    KeyValueRow(label: "交卷时间", value: formatTime(result.submittedAt))

                    NavigationLink(value: Route.review(attemptId: result.attemptId ?? attemptId)) {
                        Text("查看答题详情")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .background(Tokens.primaryGradient)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 14)

                    Button {
                        appealVisible = true
                    } label: {
                        Text("成绩申诉")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(Tokens.warning)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(Tokens.warningSoft)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 10)
                }
                Text("成绩以学校最终发布为准；如有疑问请联系考务老师。")
                    .font(.system(size: 12))
                    .foregroundColor(Tokens.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
            .padding(16)
        }
        .sheet(isPresented: $appealVisible) {
            AppealDialogView(
                examId: result.examId,
                attemptId: result.attemptId ?? attemptId,
                paperQuestionId: nil,
                questionId: nil,
                titleText: "成绩申诉（整场考试）",
                questionLabel: nil,
                isPresented: $appealVisible
            ) {
                toast = "申诉已提交，请等待处理"
            }
        }
        .toast($toast)
    }

    private func formatTime(_ value: String?) -> String {
        guard let value = value, !value.isEmpty else { return "-" }
        return value.replacingOccurrences(of: "T", with: " ").prefix(19).description
    }
}

struct ReviewView: View {
    @EnvironmentObject var env: AppEnvironment
    let attemptId: String
    let repository: CandidateRepository
    @State private var appealVisible = false
    @State private var appealPaperId = ""
    @State private var appealQuestionId = ""
    @State private var appealLabel = ""
    @State private var appealExamId = ""
    @State private var toast: String?

    init(attemptId: String, repository: CandidateRepository) {
        self.attemptId = attemptId
        self.repository = repository
    }

    var body: some View {
        RemoteContent(loader: { try await repository.review(attemptId: attemptId) }) { review in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if review.allowed == false {
                        ErrorBanner(message: policyText(review.policy))
                    } else {
                        SectionCard(padding: 14) {
                            HStack {
                                Text("共 \(review.questions?.count ?? 0) 题")
                                    .font(.system(size: 13))
                                    .foregroundColor(Tokens.textSecondary)
                                Spacer()
                                Text("得分 \(Formatters.scoreText(review.score?.totalScore))")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(Tokens.primary)
                            }
                        }
                        ForEach(Array((review.questions ?? []).enumerated()), id: \.offset) { index, item in
                            reviewCard(review, item: item, index: index)
                        }
                    }
                }
                .padding(16)
            }
        }
        .pageBackground()
        .navigationTitle("答题详情")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $appealVisible) {
            AppealDialogView(
                examId: appealExamId,
                attemptId: attemptId,
                paperQuestionId: appealPaperId,
                questionId: appealQuestionId,
                titleText: "成绩申诉（单题）",
                questionLabel: appealLabel,
                isPresented: $appealVisible
            ) {
                toast = "申诉已提交，请等待处理"
            }
        }
        .toast($toast)
    }

    private func reviewCard(_ review: AttemptReview, item: ReviewQuestion, index: Int) -> some View {
        let question = pseudoQuestion(item)
        return SectionCard {
            HStack(spacing: 8) {
                Text("第 \(index + 1) 题")
                    .font(.system(size: 15, weight: .bold))
                TagPill(text: QuestionKit.typeText(QuestionKit.resolvedType(question)), fg: Tokens.primary, bg: Tokens.primarySoft)
                if item.correct == true {
                    TagPill(text: "正确", fg: Tokens.success, bg: Tokens.successSoft)
                } else if item.correct == false {
                    TagPill(text: "错误", fg: Tokens.danger, bg: Tokens.dangerSoft)
                } else {
                    TagPill(text: "待阅卷", fg: Tokens.warning, bg: Tokens.warningSoft)
                }
                Spacer(minLength: 0)
                Text("\(Formatters.scoreText(item.score)) 分")
                    .font(.system(size: 12))
                    .foregroundColor(Tokens.textSecondary)
            }
            HStack {
                Spacer(minLength: 0)
                Button("对该题申诉") {
                    appealExamId = review.examId ?? ""
                    appealPaperId = item.paperQuestionId ?? ""
                    appealQuestionId = item.questionId ?? ""
                    appealLabel = "第 \(index + 1) 题"
                    appealVisible = true
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Tokens.warning)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Tokens.warningSoft)
                .clipShape(Capsule())
            }
            .padding(.top, 6)

            if showGroupMaterial(review, index: index), let group = item.group, let material = group.material, !material.isEmpty {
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
                .padding(.top, 10)
            }

            RichText(content: item.stem, fontSize: 15)
                .padding(.top, 8)

            if let options = item.options, !options.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(options, id: \.key) { option in
                        HStack(alignment: .top, spacing: 8) {
                            Text(option.key ?? "")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(Tokens.primary)
                            HtmlText(content: option.text ?? option.content, fontSize: 14)
                            Spacer(minLength: 0)
                        }
                    }
                }
                .padding(.top, 8)
            }

            if let image = item.interaction?["imageUrl"]?.stringValue, let url = URL(string: image) {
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
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(items, id: \.key) { entry in
                            HStack(alignment: .top, spacing: 8) {
                                Text(entry.key)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(Tokens.primary)
                                HtmlText(content: entry.content, fontSize: 14)
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .padding(.top, 8)
                }
            }

            DividerLine().padding(.vertical, 8)
            KeyValueRow(label: "我的答案", value: QuestionKit.formatInteractionAnswer(question, raw: item.myAnswerJson).isEmpty ? "未作答" : QuestionKit.formatInteractionAnswer(question, raw: item.myAnswerJson))
            if let expected = item.expected, !expected.isEmpty {
                KeyValueRow(label: "正确答案", value: expected.map { formatExpected(question, $0) }.joined(separator: " / "))
            }
            if let analysis = item.analysis, !analysis.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("解析")
                        .font(.system(size: 12))
                        .foregroundColor(Tokens.textSecondary)
                    RichText(content: analysis, fontSize: 13)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Tokens.surfaceAlt)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .padding(.top, 10)
            }
        }
    }

    private func pseudoQuestion(_ item: ReviewQuestion) -> Question {
        Question(
            paperQuestionId: item.paperQuestionId,
            questionId: item.questionId,
            type: item.typeCode,
            typeCode: item.typeCode,
            stem: item.stem,
            score: item.score,
            sortNo: nil,
            options: item.options,
            blanks: nil,
            interactionType: item.interactionType,
            interaction: item.interaction,
            group: item.group
        )
    }

    private func formatExpected(_ question: Question, _ value: String) -> String {
        let formatted = QuestionKit.formatInteractionAnswer(question, raw: QuestionKit.encodeStrings([value]))
        return formatted.isEmpty ? value : formatted
    }

    private func showGroupMaterial(_ review: AttemptReview, index: Int) -> Bool {
        let questions = review.questions ?? []
        guard questions.indices.contains(index), let groupNo = questions[index].group?.groupNo else { return false }
        guard index > 0 else { return true }
        return questions[index - 1].group?.groupNo != groupNo
    }

    private func policyText(_ policy: String?) -> String {
        switch policy {
        case "NEVER": return "本场考试不展示答题详情"
        case "AFTER_PUBLISH": return "成绩发布后可查看答题详情"
        case "AFTER_END": return "考试结束后可查看答题详情"
        default: return "暂不可查看答题详情"
        }
    }
}

struct AppealDialogView: View {
    @EnvironmentObject var env: AppEnvironment
    let examId: String?
    let attemptId: String?
    let paperQuestionId: String?
    let questionId: String?
    let titleText: String?
    let questionLabel: String?
    @Binding var isPresented: Bool
    var onSubmitted: () -> Void

    @State private var reason = ""
    @State private var expectedScore = ""
    @State private var submitting = false
    @State private var errorText = ""

    private var subtitle: String {
        if let label = questionLabel, !label.isEmpty {
            return "申诉题目：\(label)。提交后由考务老师复核。"
        }
        return "提交后由考务老师复核，处理结果会通过站内消息通知你。"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(titleText ?? "成绩申诉")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(maxWidth: .infinity)
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundColor(Tokens.textSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("申诉理由")
                            .font(.system(size: 13))
                            .foregroundColor(Tokens.textSecondary)
                        TextEditor(text: $reason)
                            .frame(minHeight: 100)
                            .padding(6)
                            .background(Tokens.surfaceAlt)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .onChange(of: reason) { value in
                                if value.count > 500 { reason = String(value.prefix(500)) }
                            }
                        Text("\(reason.count)/500")
                            .font(.system(size: 11))
                            .foregroundColor(Tokens.textTertiary)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("期望分数")
                            .font(.system(size: 13))
                            .foregroundColor(Tokens.textSecondary)
                        TextField("可不填", text: $expectedScore)
                            .keyboardType(.decimalPad)
                            .textFieldStyle(.roundedBorder)
                    }

                    if !errorText.isEmpty {
                        Text(errorText)
                            .font(.system(size: 12))
                            .foregroundColor(Tokens.danger)
                    }

                    HStack(spacing: 10) {
                        SecondaryButton(title: "取消") { isPresented = false }
                        PrimaryButton(title: "提交申诉", loading: submitting, enabled: !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                            submit()
                        }
                        .disabled(submitting)
                    }
                    .padding(.top, 6)
                }
                .padding(16)
            }
            .pageBackground()
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("关闭") { isPresented = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func submit() {
        let trimmed = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        submitting = true
        errorText = ""
        var payload: [String: Any] = ["reason": trimmed]
        if !expectedScore.isEmpty { payload["expectedScore"] = expectedScore }
        if let attemptId = attemptId, !attemptId.isEmpty { payload["attemptId"] = attemptId }
        if let paperQuestionId = paperQuestionId, !paperQuestionId.isEmpty { payload["paperQuestionId"] = paperQuestionId }
        if let examId = examId, !examId.isEmpty { payload["examId"] = examId }
        if let questionId = questionId, !questionId.isEmpty { payload["questionId"] = questionId }
        Task { @MainActor in
            do {
                _ = try await env.repository.createAppeal(payload)
                submitting = false
                isPresented = false
                onSubmitted()
            } catch {
                submitting = false
                errorText = (error as? ApiError)?.errorDescription ?? "提交失败"
            }
        }
    }
}
