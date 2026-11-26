import SwiftUI
import UIKit

struct ExamTakingView: View {
    @EnvironmentObject var env: AppEnvironment
    @StateObject private var vm: ExamTakingViewModel
    @State private var showSheet = false
    @State private var showConfirm = false
    @State private var resultId = ""
    @State private var showResult = false
    @State private var fullscreenAcknowledged = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    init(examId: String, repository: CandidateRepository) {
        _vm = StateObject(wrappedValue: ExamTakingViewModel(examId: examId, repository: repository))
    }

    var body: some View {
        ZStack {
            takingBody
            if vm.antiCheat.watermark == true, vm.attempt != nil {
                WatemarkOverlay(text: vm.watermarkText)
            }
        }
        .pageBackground()
        .navigationTitle(attemptTitle)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("返回") {
                    Task {
                        await vm.flushPending()
                        vm.toast = "已自动保存，可稍后断线续考"
                        dismiss()
                    }
                }
                .font(.system(size: 13))
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                CountdownText(remaining: vm.remaining)
            }
        }
        .toast($vm.toast)
        .sheet(isPresented: $showSheet) { answerSheet }
        .alert("交卷确认", isPresented: $showConfirm) {
            Button("确认交卷", role: .destructive) {
                Task { await vm.submit(auto: false) }
            }
            Button("再检查一下", role: .cancel) {}
        } message: {
            Text("交卷后不可再修改答案，确认交卷？")
        }
        .navigationDestination(isPresented: $showResult) {
            ResultView(attemptId: resultId, repository: env.repository)
        }
        .onChange(of: vm.submittedAttemptId) { value in
            guard let value = value, !value.isEmpty else { return }
            resultId = value
            showResult = true
        }
        .onChange(of: vm.antiCheat.fullscreenRequired) { required in
            if required != true { fullscreenAcknowledged = true }
        }
        .onChange(of: scenePhase) { phase in
            vm.reportEvent(phase == .active ? "FOCUS" : "APP_SWITCH", phase == .active ? "active" : "inactive")
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.userDidTakeScreenshotNotification)) { _ in
            vm.reportEvent("SCREENSHOT", "screenshot")
        }
        .task { await vm.loadIfNeeded() }
        .onAppear { vm.reportEvent("FOCUS", "onAppear") }
        .onDisappear { vm.reportEvent("APP_SWITCH", "onDisappear") }
    }

    @ViewBuilder
    private var takingBody: some View {
        switch vm.state {
        case .idle, .loading:
            VStack(spacing: 12) {
                LoadingView()
                Text("正在加载试卷…")
                    .font(.system(size: 13))
                    .foregroundColor(Tokens.textSecondary)
            }
        case .failure(let message):
            VStack(spacing: 12) {
                ErrorBanner(message: message)
                SecondaryButton(title: "重试") { Task { await vm.load() } }
            }
            .padding(Tokens.pagePadding)
        case .success:
            content
        }
    }

    private var attemptTitle: String {
        if case .success(let attempt) = vm.state, let name = attempt.examName, !name.isEmpty { return name }
        return "在线作答"
    }

    private var content: some View {
        VStack(spacing: 0) {
            if !vm.warningText.isEmpty {
                Text(vm.warningText)
                    .font(.system(size: 13))
                    .foregroundColor(Tokens.warning)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Tokens.warningSoft)
            }

            HStack(spacing: 8) {
                Text("第 \(vm.currentIndex + 1) / \(vm.units.count) 题")
                    .font(.system(size: 13))
                    .foregroundColor(Tokens.textSecondary)
                Spacer(minLength: 0)
                Text("已答 \(vm.answeredCount) · 已保存 \(vm.savedCount)")
                    .font(.system(size: 13))
                    .foregroundColor(Tokens.textSecondary)
                Spacer(minLength: 0)
                Text("\(Formatters.scoreText(vm.currentScore)) 分")
                    .font(.system(size: 13))
                    .foregroundColor(Tokens.textSecondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Tokens.primarySoft.opacity(0.95))

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Tokens.surfaceAlt
                    LinearGradient(colors: [Tokens.primary, Tokens.primaryLight], startPoint: .leading, endPoint: .trailing)
                        .frame(width: geo.size.width * CGFloat(vm.progressPercent) / 100)
                }
            }
            .frame(height: 3)

            ScrollView {
                Group {
                    if let unit = vm.currentUnit {
                        if let group = unit.group, !(group.groupNo ?? "").isEmpty {
                            CompositeQuestionView(vm: vm, number: vm.currentIndex + 1, group: group, questions: unit.questions)
                        } else if let question = unit.questions.first {
                            singleCard(question)
                        }
                    } else {
                        EmptyStateView(text: "暂无题目")
                    }
                }
                .padding(16)
            }

            HStack(spacing: 10) {
                SecondaryButton(title: "上一题", enabled: vm.hasPrev) { vm.prevUnit() }
                SecondaryButton(title: "答题卡") { showSheet = true }
                Spacer(minLength: 0)
                if vm.hasNext {
                    Button { vm.nextUnit() } label: {
                        bottomTitle("下一题", color: Tokens.primary)
                    }
                    .buttonStyle(.plain)
                } else {
                    Button { showConfirm = true } label: {
                        bottomTitle("交卷", color: Tokens.success)
                    }
                    .buttonStyle(.plain)
                    .disabled(vm.submitting)
                }
            }
            .padding(12)
            .background(Tokens.surface)
        }
        .overlay {
            if vm.locked {
                overlayCard(
                    title: "作答已锁定",
                    desc: "检测到异常行为，请在 \(vm.lockRemaining) 秒后继续；如有疑问请联系监考老师。",
                    button: nil,
                    action: nil
                )
            } else if vm.antiCheat.fullscreenRequired == true && !fullscreenAcknowledged {
                overlayCard(
                    title: "请进入全屏继续考试",
                    desc: "考试要求全屏作答，退出全屏会被记录并计入风险。",
                    button: "进入全屏"
                ) {
                    fullscreenAcknowledged = true
                }
            }
        }
    }

    private func singleCard(_ question: Question) -> some View {
        let type = QuestionKit.resolvedType(question)
        let color = Tokens.typeColor(type)
        return SectionCard {
            HStack(spacing: 8) {
                Text("第 \(vm.currentIndex + 1) 题")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Tokens.textPrimary)
                TagPill(text: QuestionKit.typeText(type), fg: color.fg, bg: color.bg)
                Spacer(minLength: 0)
                Text(saveStatusText(question))
                    .font(.system(size: 11))
                    .foregroundColor(saveStatusColor(question))
                Button { vm.toggleFlag(question) } label: {
                    Text("标记")
                        .font(.system(size: 12))
                        .foregroundColor(vm.answer(of: question).flagged ? Tokens.warning : Tokens.textSecondary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(vm.answer(of: question).flagged ? Tokens.warningSoft : Tokens.surfaceAlt)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            RichText(content: question.stem, fontSize: 16)
                .padding(.top, 14)
            QuestionAnswerArea(vm: vm, question: question)
                .padding(.top, 14)
        }
    }

    private func bottomTitle(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 14, weight: .medium))
            .foregroundColor(.white)
            .padding(.horizontal, 20)
            .frame(minHeight: 44)
            .background(color)
            .clipShape(Capsule())
    }

    private func saveStatusText(_ question: Question) -> String {
        switch vm.saveStatus[question.paperQuestionId ?? ""] ?? "pending" {
        case "saving": return "保存中"
        case "saved": return "已保存"
        case "error": return "保存失败"
        default: return "待保存"
        }
    }

    private func saveStatusColor(_ question: Question) -> Color {
        switch vm.saveStatus[question.paperQuestionId ?? ""] ?? "pending" {
        case "saved": return Tokens.success
        case "error": return Tokens.danger
        default: return Tokens.textTertiary
        }
    }

    private var answerSheet: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 5), spacing: 10) {
                        ForEach(Array(vm.units.enumerated()), id: \.offset) { index, unit in
                            Button {
                                vm.jump(to: index)
                                showSheet = false
                            } label: {
                                Text("\(index + 1)")
                                    .font(.system(size: 15, weight: index == vm.currentIndex ? .bold : .regular))
                                    .foregroundColor(index == vm.currentIndex ? Tokens.primary : Tokens.textPrimary)
                                    .frame(maxWidth: .infinity, minHeight: 42)
                                    .background(vm.unitAnswered(unit) ? Tokens.primarySoft : Tokens.surface)
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .stroke(
                                                index == vm.currentIndex ? Tokens.primary : (unit.questions.contains { vm.answer(of: $0).flagged } ? Tokens.warning : Tokens.border),
                                                lineWidth: index == vm.currentIndex ? 2 : 1
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(16)
                }
                PrimaryButton(title: "交卷", loading: vm.submitting) {
                    showSheet = false
                    showConfirm = true
                }
                .padding(16)
                .background(Tokens.surface)
            }
            .pageBackground()
            .navigationTitle("答题卡")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("关闭") { showSheet = false }
                }
            }
        }
    }

    private func overlayCard(title: String, desc: String, button: String?, action: (() -> Void)?) -> some View {
        ZStack {
            Color(hex: 0x0F172A).opacity(0.62).ignoresSafeArea()
            VStack(spacing: 10) {
                Text(title)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(Tokens.textPrimary)
                Text(desc)
                    .font(.system(size: 14))
                    .foregroundColor(Tokens.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                if let button = button, let action = action {
                    PrimaryButton(title: button, action: action)
                        .padding(.top, 8)
                }
            }
            .padding(24)
            .frame(maxWidth: 360)
            .background(Tokens.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: .black.opacity(0.25), radius: 30, x: 0, y: 20)
            .padding(24)
        }
    }
}

private struct WatemarkOverlay: View {
    let text: String

    var body: some View {
        GeometryReader { geo in
            let columns = Array(repeating: GridItem(.flexible(), spacing: 20), count: 3)
            LazyVGrid(columns: columns, spacing: 90) {
                ForEach(0..<16, id: \.self) { _ in
                    Text(text)
                        .font(.system(size: 14))
                        .foregroundColor(Tokens.primary)
                        .opacity(0.06)
                        .lineLimit(1)
                }
            }
            .padding(40)
            .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
            .rotationEffect(.degrees(-18))
            .scaleEffect(1.15)
        }
        .allowsHitTesting(false)
    }
}
