import SwiftUI

private struct ExamFilterOption: Identifiable {
    let value: String
    let label: String
    var id: String { value }
}

struct ExamListView: View {
    @EnvironmentObject var env: AppEnvironment
    @Environment(\.openURL) private var openURL

    @State private var keyword = ""
    @State private var appliedKeyword = ""
    @State private var period = ""
    @State private var paidFilter = ""
    @State private var sort = "startAsc"
    @State private var reload = 0

    @State private var passwordDialog = false
    @State private var passwordValue = ""
    @State private var pendingExamId: String?
    @State private var pendingResult = false

    @State private var toast: String?
    @State private var goExamTaking = false
    @State private var goResult = false
    @State private var targetExamId = ""
    @State private var targetAttemptId = ""

    private let paidOptions: [ExamFilterOption] = [
        ExamFilterOption(value: "", label: "全部"),
        ExamFilterOption(value: "false", label: "免费"),
        ExamFilterOption(value: "true", label: "付费")
    ]

    private let periodOptions: [ExamFilterOption] = [
        ExamFilterOption(value: "", label: "全部时间"),
        ExamFilterOption(value: "UPCOMING", label: "未开始"),
        ExamFilterOption(value: "ONGOING", label: "进行中"),
        ExamFilterOption(value: "ENDED", label: "已结束")
    ]

    private let sortOptions: [ExamFilterOption] = [
        ExamFilterOption(value: "startAsc", label: "时间从早到晚"),
        ExamFilterOption(value: "name", label: "名称")
    ]

    private var params: [String: String] {
        var result: [String: String] = [:]
        let trimmed = appliedKeyword.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { result["keyword"] = trimmed }
        if !paidFilter.isEmpty { result["paid"] = paidFilter }
        if !sort.isEmpty { result["sort"] = sort }
        return result
    }

    private var listKey: String { "\(appliedKeyword)|\(paidFilter)|\(sort)|\(reload)" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                filterCard

                RemoteContent(
                    loader: {
                        async let assigned = env.repository.exams(params)
                        async let openList = env.repository.openExams()
                        return (try await assigned, try await openList)
                    },
                    emptyCheck: { _ in false }
                ) { data in
                    let (assigned, openList) = data
                    let assignedIds = Set(assigned.compactMap { $0.id })
                    let assignedVisible = assigned
                        .filter { matchPeriod($0.startTime, $0.endTime) }
                        .sorted { startAscending($0, $1) }
                    let openVisible = openList
                        .filter { !assignedIds.contains($0.id ?? "") }
                        .filter { matchPeriod($0.startTime, $0.endTime) }
                        .sorted { startAscending($0, $1) }
                    VStack(alignment: .leading, spacing: 12) {
                        if assignedVisible.isEmpty && openVisible.isEmpty {
                            EmptyStateView(text: "暂无考试")
                        }
                        ForEach(assignedVisible) { exam in
                            examCard(exam)
                        }
                        if !openVisible.isEmpty {
                            SectionHeader(title: "开放考试")
                            ForEach(openVisible) { exam in
                                openCard(exam)
                            }
                        }
                    }
                }
                .id(listKey)
            }
            .padding(.horizontal, Tokens.pagePadding)
            .padding(.top, 10)
            .padding(.bottom, 24)
        }
        .pageBackground()
        .navigationTitle("我的考试")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("首页") { env.selectedTab = .home }
                    .font(.system(size: 13))
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("退出") {
                    Task {
                        _ = try? await env.repository.logout()
                        env.session.clear()
                    }
                }
                    .font(.system(size: 13))
            }
        }
        .toast($toast)
        .alert("请输入考试密码", isPresented: $passwordDialog) {
            SecureField("请输入考试密码", text: $passwordValue)
            Button("确定") {
                let password = passwordValue.trimmingCharacters(in: .whitespacesAndNewlines)
                guard let examId = pendingExamId, !password.isEmpty else {
                    toast = "请输入考试密码"
                    return
                }
                let asResult = pendingResult
                pendingExamId = nil
                passwordDialog = false
                launchExam(examId: examId, result: asResult, password: password)
            }
            Button("取消", role: .cancel) { pendingExamId = nil }
        } message: {
            Text("该考试需要输入密码后才能进入")
        }
        .navigationDestination(isPresented: $goExamTaking) {
            ExamTakingView(examId: targetExamId, repository: env.repository)
        }
        .navigationDestination(isPresented: $goResult) {
            ResultView(attemptId: targetAttemptId, repository: env.repository)
        }
    }

    private var filterCard: some View {
        SectionCard {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(Tokens.textTertiary)
                TextField("搜索考试名称", text: $keyword)
                    .font(.system(size: 13))
                    .submitLabel(.search)
                    .onSubmit {
                        appliedKeyword = keyword
                        reload += 1
                    }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Tokens.surfaceAlt.opacity(0.6))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            HStack(spacing: 8) {
                Menu {
                    ForEach(periodOptions) { option in
                        Button(option.label) { period = option.value }
                    }
                } label: {
                    filterLabel(periodOptions.first { $0.value == period }?.label ?? "全部时间")
                }
                Menu {
                    ForEach(paidOptions) { option in
                        Button(option.label) { paidFilter = option.value }
                    }
                } label: {
                    filterLabel(paidOptions.first { $0.value == paidFilter }?.label ?? "全部")
                }
                Menu {
                    ForEach(sortOptions) { option in
                        Button(option.label) { sort = option.value }
                    }
                } label: {
                    filterLabel(sortOptions.first { $0.value == sort }?.label ?? "时间从早到晚")
                }
                Spacer(minLength: 0)
                SmallAction(text: "筛选") {
                    appliedKeyword = keyword
                    reload += 1
                }
            }
            .padding(.top, 10)
        }
    }

    private func filterLabel(_ text: String) -> some View {
        HStack(spacing: 3) {
            Text(text).font(.system(size: 12))
            Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
        }
        .foregroundColor(Tokens.textSecondary)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Tokens.surfaceAlt)
        .clipShape(Capsule())
    }

    private func examCard(_ exam: ExamSummary) -> some View {
        let tag = examTag(exam.attemptStatus)
        return SectionCard {
            VStack(alignment: .leading, spacing: 8) {
                if let cover = exam.coverUrl, let url = URL(string: cover) {
                    AsyncImage(url: url) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        Tokens.surfaceAlt
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 130)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(exam.name ?? "")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(Tokens.textPrimary)
                            .lineLimit(2)
                        HStack(spacing: 0) {
                            Text(exam.paperName?.isEmpty == false ? exam.paperName! : "未命名试卷")
                                .font(.system(size: 13))
                                .foregroundColor(Tokens.textSecondary)
                            if let price = exam.displayPrice {
                                Text(" · ￥\(Formatters.scoreText(price))")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(Tokens.danger)
                            }
                        }
                        if let intro = exam.intro, !intro.isEmpty {
                            Text(intro)
                                .font(.system(size: 12))
                                .foregroundColor(Tokens.textSecondary)
                                .lineLimit(2)
                        }
                    }
                    Spacer(minLength: 0)
                    TagPill(text: tag.text, fg: tag.fg, bg: tag.bg)
                }
                HStack(alignment: .top, spacing: 14) {
                    MiniMeta(label: "开始", value: displayTime(exam.startEpochMillis, exam.startTime))
                    MiniMeta(label: "结束", value: displayTime(exam.endEpochMillis, exam.endTime))
                    MiniMeta(label: "时长", value: Formatters.durationText(exam.durationSeconds))
                    if let total = exam.totalScore {
                        MiniMeta(label: "总分", value: Formatters.scoreText(total))
                    }
                    if let score = exam.score {
                        MiniMeta(label: "成绩", value: Formatters.scoreText(score), valueColor: Tokens.primary)
                    }
                }
                .padding(.top, 2)
                HStack(spacing: 10) {
                    if canStartExam(exam.attemptStatus) {
                        MiniGradientButton(title: "开始/继续作答") {
                            launchExam(examId: exam.id ?? "")
                        }
                    }
                    if ["SUBMITTED", "GRADED"].contains(exam.attemptStatus ?? "") {
                        MiniSoftButton(title: "查看成绩") {
                            launchExam(examId: exam.id ?? "", result: true)
                        }
                    }
                }
                .padding(.top, 4)
            }
        }
    }

    private func openCard(_ exam: OpenExamSummary) -> some View {
        let tag = openTag(exam)
        return SectionCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(exam.name ?? "")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(Tokens.textPrimary)
                            .lineLimit(2)
                        HStack(spacing: 0) {
                            Text(accessModeText(exam.accessMode))
                                .font(.system(size: 13))
                                .foregroundColor(Tokens.textSecondary)
                            if let price = exam.price, price > 0 {
                                Text(" / ￥\(Formatters.scoreText(price))")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(Tokens.danger)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                    TagPill(text: tag.text, fg: tag.fg, bg: tag.bg)
                }
                HStack(alignment: .top, spacing: 14) {
                    MiniMeta(label: "开始", value: displayTime(exam.startEpochMillis, exam.startTime))
                    MiniMeta(label: "结束", value: displayTime(exam.endEpochMillis, exam.endTime))
                    MiniMeta(label: "时长", value: Formatters.durationText(exam.durationSeconds))
                    if let total = exam.totalScore {
                        MiniMeta(label: "总分", value: Formatters.scoreText(total))
                    }
                }
                HStack(spacing: 10) {
                    if isRegistrationMode(exam) {
                        MiniSoftButton(title: "去报名") { openRegistration() }
                    }
                    if exam.eligibility == "NEED_PAYMENT" {
                        MiniGradientButton(title: "缴费进入") { payOpen(exam) }
                    } else if exam.eligibility == "READY_TO_START" {
                        MiniGradientButton(title: "开始作答") { launchExam(examId: exam.id ?? "") }
                    } else {
                        TagPill(text: conditionText(exam), fg: Tokens.warning, bg: Tokens.warningSoft)
                    }
                }
                .padding(.top, 4)
            }
        }
    }

    // MARK: - 操作

    private func launchExam(examId: String, result: Bool = false, password: String? = nil) {
        guard !examId.isEmpty else { return }
        Task { @MainActor in
            do {
                let state = try await env.repository.startExam(examId: examId, password: password)
                if result || state.status == "SUBMITTED" || state.status == "GRADED" {
                    let attemptId = state.attemptId ?? ""
                    if attemptId.isEmpty {
                        toast = "暂无成绩"
                    } else {
                        targetAttemptId = attemptId
                        goResult = true
                    }
                } else {
                    targetExamId = examId
                    goExamTaking = true
                }
            } catch {
                let message = (error as? ApiError)?.errorDescription ?? "无法开始考试"
                if password == nil && message.contains("密码") {
                    pendingExamId = examId
                    pendingResult = result
                    passwordValue = ""
                    passwordDialog = true
                } else {
                    toast = message
                }
            }
        }
    }

    private func payOpen(_ exam: OpenExamSummary) {
        let examId = exam.id ?? ""
        guard !examId.isEmpty else { return }
        Task { @MainActor in
            do {
                _ = try await env.repository.payOpenExam(examId: examId)
                toast = "缴费成功，已加入考试"
                reload += 1
                launchExam(examId: examId)
            } catch {
                toast = (error as? ApiError)?.errorDescription ?? "缴费失败"
            }
        }
    }

    private func openRegistration() {
        var base = AppConfig.registrationUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        while base.hasSuffix("/") { base.removeLast() }
        guard !base.isEmpty else {
            toast = "报名入口未配置"
            return
        }
        if let url = URL(string: base + "/campaigns") {
            openURL(url)
        } else {
            toast = "报名入口未配置"
        }
    }

    private func matchPeriod(_ start: String?, _ end: String?) -> Bool {
        if period.isEmpty { return true }
        let now = Date()
        let startAt = parseDate(start)
        let endAt = parseDate(end)
        switch period {
        case "UPCOMING": return startAt.map { $0 > now } ?? false
        case "ONGOING":
            return (startAt == nil || startAt! <= now) && (endAt == nil || endAt! >= now)
        case "ENDED": return endAt.map { $0 < now } ?? false
        default: return true
        }
    }

    private func parseDate(_ value: String?) -> Date? {
        guard let value = value, !value.isEmpty else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: value) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        if let date = formatter.date(from: value) { return date }
        let fallback = DateFormatter()
        fallback.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return fallback.date(from: value.replacingOccurrences(of: "T", with: " "))
    }

    private func startAscending<T: ExamTimeSortable>(_ lhs: T, _ rhs: T) -> Bool {
        let left = parseDate(lhs.sortTime)?.timeIntervalSince1970 ?? Double.greatestFiniteMagnitude
        let right = parseDate(rhs.sortTime)?.timeIntervalSince1970 ?? Double.greatestFiniteMagnitude
        return left < right
    }

    private func isRegistrationMode(_ exam: OpenExamSummary) -> Bool {
        exam.accessMode == "REGISTER" || exam.accessMode == "APPROVAL"
    }
}

private protocol ExamTimeSortable {
    var sortTime: String? { get }
}

extension ExamSummary: ExamTimeSortable {
    var sortTime: String? { startTime }
}

extension OpenExamSummary: ExamTimeSortable {
    var sortTime: String? { startTime }
}

private struct MiniMeta: View {
    let label: String
    let value: String
    var valueColor: Color = Tokens.textSecondary

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: 10))
                .foregroundColor(Tokens.textTertiary)
            Text(value)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(valueColor)
                .lineLimit(1)
        }
    }
}

private struct MiniGradientButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(Tokens.primaryGradient)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct MiniSoftButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(Tokens.primary)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(Tokens.primarySoft)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private func examTag(_ status: String?) -> (text: String, fg: Color, bg: Color) {
    switch (status ?? "").uppercased() {
    case "IN_PROGRESS", "STARTED":
        return ("作答中", Tokens.primary, Tokens.primarySoft)
    case "GRADED":
        return ("已出分", Tokens.success, Tokens.successSoft)
    case "SUBMITTED", "GRADING":
        return ("已交卷", Tokens.warning, Tokens.warningSoft)
    case "ABSENT":
        return ("缺考", Tokens.danger, Tokens.dangerSoft)
    case "EXPIRED":
        return ("已过期", Tokens.textSecondary, Tokens.surfaceAlt)
    default:
        return (Formatters.attemptStatusLabel(status), Tokens.textSecondary, Tokens.surfaceAlt)
    }
}

private func canStartExam(_ status: String?) -> Bool {
    !["SUBMITTED", "GRADED", "REGISTERED", "REJECTED", "CANCELLED"].contains(status ?? "")
}

private func openTag(_ exam: OpenExamSummary) -> (text: String, fg: Color, bg: Color) {
    switch exam.eligibility {
    case "READY_TO_START": return ("可开始", Tokens.success, Tokens.successSoft)
    case "NEED_PAYMENT": return ("待缴费", Tokens.warning, Tokens.warningSoft)
    default: return ("需条件", Tokens.textSecondary, Tokens.surfaceAlt)
    }
}

private func accessModeText(_ mode: String?) -> String {
    switch mode {
    case "PAID": return "付费考试"
    case "PASSWORD": return "密码考试"
    case "VIP": return "VIP 考试"
    case "POINTS": return "积分考试"
    case "QRCODE": return "扫码考试"
    case "ORG_POSITION": return "部门考试"
    case "REGISTER": return "报名考试"
    case "APPROVAL": return "申报审核"
    case "CLASS": return "班级考试"
    case "FIXED": return "固定人群"
    default: return mode ?? "开放考试"
    }
}

private func conditionText(_ exam: OpenExamSummary) -> String {
    switch exam.accessMode {
    case "REGISTER": return "请先报名"
    case "APPROVAL": return "审核中"
    default: return accessModeText(exam.accessMode)
    }
}

private func displayTime(_ epoch: String?, _ fallback: String?) -> String {
    let formatted = Formatters.epochToDateTime(epoch)
    if !formatted.isEmpty { return formatted }
    guard let fallback = fallback, !fallback.isEmpty else { return "-" }
    return fallback.replacingOccurrences(of: "T", with: " ").prefix(16).description
}
