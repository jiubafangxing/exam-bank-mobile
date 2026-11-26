import Foundation
import SwiftUI
import PhotosUI

// MARK: - 成绩

struct ScoreView: View {
    @EnvironmentObject var env: AppEnvironment
    @State private var records: [ScoreRecord] = []
    @State private var page = 1
    @State private var total = 0
    @State private var loading = true
    @State private var loadingMore = false
    @State private var errorText = ""
    @State private var appealVisible = false
    @State private var appealExamId = ""
    @State private var toast: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if loading && records.isEmpty {
                    LoadingView()
                } else if !errorText.isEmpty && records.isEmpty {
                    ErrorBanner(message: errorText)
                } else if records.isEmpty {
                    EmptyStateView(text: "暂无成绩记录")
                } else {
                    ForEach(records) { score in
                        SectionCard {
                            HStack {
                                Text(score.examName ?? "考试")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(Tokens.textPrimary)
                                    .lineLimit(1)
                                Spacer()
                                Text(Formatters.scoreText(score.totalScore))
                                    .font(.system(size: 24, weight: .bold))
                                    .foregroundColor(Tokens.primary)
                            }
                            HStack(spacing: 16) {
                                Text("客观题：\(Formatters.scoreText(score.objectiveScore))")
                                Text("主观题：\(Formatters.scoreText(score.subjectiveScore))")
                                TagPill(
                                    text: score.status == "PUBLISHED" ? "已发布" : "待发布",
                                    fg: score.status == "PUBLISHED" ? Tokens.success : Tokens.warning,
                                    bg: score.status == "PUBLISHED" ? Tokens.successSoft : Tokens.warningSoft
                                )
                            }
                            .font(.system(size: 13))
                            .foregroundColor(Tokens.textSecondary)
                            if let published = score.publishedAt, !published.isEmpty {
                                Text("发布时间：\(published)")
                                    .font(.system(size: 12))
                                    .foregroundColor(Tokens.textTertiary)
                                    .padding(.top, 6)
                            }
                            HStack {
                                Spacer(minLength: 0)
                                Button("成绩申诉") {
                                    appealExamId = score.examId ?? ""
                                    appealVisible = true
                                }
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(Tokens.primary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Tokens.primarySoft)
                                .clipShape(Capsule())
                            }
                            .padding(.top, 8)
                        }
                    }
                    if records.count < total {
                        SecondaryButton(title: loadingMore ? "加载中…" : "加载更多") {
                            guard !loadingMore else { return }
                            Task { await load(page + 1) }
                        }
                        .padding(.top, 8)
                    }
                }
            }
            .padding(16)
        }
        .pageBackground()
        .navigationTitle("我的成绩")
        .navigationBarTitleDisplayMode(.inline)
        .task { if records.isEmpty { await load(1) } }
        .sheet(isPresented: $appealVisible) {
            AppealDialogView(
                examId: appealExamId,
                attemptId: nil,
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

    private func load(_ nextPage: Int) async {
        if nextPage == 1 { loading = true } else { loadingMore = true }
        defer { loading = false; loadingMore = false }
        do {
            let res = try await env.repository.scores(page: nextPage, size: 20)
            let recs = res.records ?? []
            records = nextPage == 1 ? recs : records + recs
            total = res.total ?? records.count
            page = nextPage
            errorText = ""
        } catch {
            errorText = (error as? ApiError)?.errorDescription ?? "加载失败"
        }
    }
}

struct AnalysisView: View {
    @EnvironmentObject var env: AppEnvironment

    var body: some View {
        RemoteContent(loader: { try await env.repository.analysis() }) { a in
            let weak = (a.weakPoints?.isEmpty == false ? (a.weakPoints ?? []) : (a.weakestTypes ?? []))
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    SectionCard {
                        HStack(spacing: 10) {
                            StatTile(label: "总考试", value: "\(a.totalExams ?? 0)", tint: Tokens.primary, bg: Tokens.primarySoft)
                            StatTile(label: "已参加", value: "\(a.attendedExams ?? 0)", tint: Tokens.accent, bg: Tokens.accentSoft)
                            StatTile(label: "平均分", value: a.avgScore == nil && a.averageScore == nil ? "-" : Formatters.scoreText(a.avgScore ?? a.averageScore), tint: Tokens.amber, bg: Tokens.amberSoft)
                            StatTile(label: "及格率", value: a.passRate == nil ? "-" : "\(Int(a.passRate!))%", tint: Tokens.success, bg: Tokens.successSoft)
                        }
                    }
                    SectionCard {
                        Text("分数范围")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Tokens.textPrimary)
                        HStack {
                            Text("最低：\(a.lowestScore == nil ? "-" : Formatters.scoreText(a.lowestScore))")
                            Spacer()
                            Text("最高：\(a.highestScore == nil ? "-" : Formatters.scoreText(a.highestScore))")
                        }
                        .font(.system(size: 13))
                        .foregroundColor(Tokens.textSecondary)
                        .padding(.top, 8)
                    }
                    if !weak.isEmpty {
                        SectionCard {
                            Text("薄弱知识点")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(Tokens.textPrimary)
                            HStack(spacing: 8) {
                                ForEach(weak, id: \.self) { point in
                                    TagPill(text: point, fg: Tokens.warning, bg: Tokens.warningSoft)
                                }
                            }
                            .padding(.top, 8)
                        }
                    }
                    if (a.totalExams ?? 0) == 0 {
                        EmptyStateView(text: "暂无考试数据")
                    }
                }
                .padding(16)
            }
        }
        .pageBackground()
        .navigationTitle("个人分析")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct AnalysisCell: View {
    let title: String
    let value: String
    var body: some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 19, weight: .bold)).foregroundColor(Tokens.primary)
            Text(title).font(.system(size: 12)).foregroundColor(Tokens.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 排行榜

struct RankingView: View {
    @EnvironmentObject var env: AppEnvironment
    @State private var tab = 0

    var body: some View {
        VStack(spacing: 0) {
            Picker("排行", selection: $tab) {
                Text("积分排行").tag(0)
                Text("班级排行").tag(1)
            }
            .pickerStyle(.segmented)
            .padding(16)

            RemoteContent(
                loader: { tab == 0 ? try await env.repository.pointsRanking() : try await env.repository.classRanking() },
                emptyCheck: { $0.isEmpty }
            ) { rows in
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(rows) { row in
                            let isClass = tab == 1
                            let title = isClass
                                ? (row.className ?? row.classId ?? "")
                                : ((row.name?.isEmpty == false) ? (row.name ?? "") : (row.memberNo ?? row.userId ?? ""))
                            let subtitle = isClass ? "\(row.participants ?? 0) 人参考" : (row.levelCode ?? "")
                            let value = isClass ? Formatters.scoreText(row.averageScore ?? row.score) : "\(row.points ?? 0) 分"
                            SectionCard {
                                HStack {
                                    Text("\(row.rank ?? 0)")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundColor((row.rank ?? 0) <= 3 ? Tokens.warning : Tokens.textSecondary)
                                        .frame(width: 36, alignment: .leading)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(title).font(.system(size: 15, weight: row.isMe == true ? .bold : .medium))
                                        if !subtitle.isEmpty {
                                            Text(subtitle).font(.system(size: 12)).foregroundColor(Tokens.textSecondary)
                                        }
                                    }
                                    Spacer()
                                    Text(value).font(.system(size: 15, weight: .semibold)).foregroundColor(Tokens.primary)
                                }
                            }
                        }
                    }
                    .padding(16)
                }
            }
            .id(tab)
        }
        .pageBackground()
        .navigationTitle("排行榜")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ClassView: View {
    @EnvironmentObject var env: AppEnvironment
    @State private var tab = 0
    @State private var keyword = ""
    @State private var paidFilter = ""      // "", "false", "true"
    @State private var sort = ""            // "", priceAsc, priceDesc, students, newest
    @State private var reload = 0
    @State private var showPasswordDialog = false
    @State private var password = ""
    @State private var pendingPasswordClass: ClassItem?
    @State private var paidTarget: ClassItem?
    @State private var toast: String?

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                HStack {
                    TextField("搜索班级", text: $keyword)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { reload += 1 }
                    SecondaryButton(title: "搜索") { reload += 1 }
                }
                HStack(spacing: 8) {
                    Picker("付费", selection: $paidFilter) {
                        Text("全部").tag("")
                        Text("免费").tag("false")
                        Text("付费").tag("true")
                    }
                    .pickerStyle(.menu)
                    Picker("排序", selection: $sort) {
                        Text("默认").tag("")
                        Text("价格↑").tag("priceAsc")
                        Text("价格↓").tag("priceDesc")
                        Text("人数").tag("students")
                        Text("最新").tag("newest")
                    }
                    .pickerStyle(.menu)
                    Spacer()
                }
                Picker("班级", selection: $tab) {
                    Text("全部班级").tag(0)
                    Text("我的班级").tag(1)
                }
                .pickerStyle(.segmented)
            }
            .padding(16)

            RemoteContent(
                loader: {
                    if tab == 1 {
                        return try await env.repository.myClasses()
                    }
                    var params: [String: String] = [:]
                    if !keyword.isEmpty { params["keyword"] = keyword }
                    if !paidFilter.isEmpty { params["paid"] = paidFilter }
                    if !sort.isEmpty { params["sort"] = sort }
                    return try await env.repository.classes(params)
                },
                emptyCheck: { $0.isEmpty },
                emptyText: "暂无班级"
            ) { list in
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(list) { cls in
                            SectionCard {
                                HStack(spacing: 12) {
                                    if let cover = cls.coverUrl, let url = URL(string: cover) {
                                        AsyncImage(url: url) { image in image.resizable().scaledToFill() } placeholder: { Tokens.surfaceAlt }
                                            .frame(width: 72, height: 72).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    }
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(cls.name ?? "").font(.system(size: 16, weight: .semibold))
                                        Text(cls.description ?? "暂无简介").font(.system(size: 12)).foregroundColor(Tokens.textSecondary).lineLimit(2)
                                        HStack(spacing: 8) {
                                            TagPill(text: joinModeText(cls.joinMode))
                                            if (cls.price ?? 0) > 0 {
                                                Text("¥\(Formatters.scoreText(cls.price))").font(.system(size: 12)).foregroundColor(Tokens.danger)
                                            }
                                            Text("\(cls.studentCount ?? cls.memberCount ?? 0) 人").font(.system(size: 12)).foregroundColor(Tokens.textSecondary)
                                        }
                                    }
                                    Spacer()
                                    if cls.joined == true {
                                        TagPill(text: "已加入", fg: Tokens.success, bg: Tokens.successSoft)
                                    } else if cls.joinStatus == "PENDING" {
                                        TagPill(text: "审核中", fg: Tokens.warning, bg: Tokens.warningSoft)
                                    } else {
                                        SecondaryButton(title: "加入") { join(cls) }
                                    }
                                }
                            }
                        }
                    }
                    .padding(16)
                }
            }
            .id("\(tab)-\(paidFilter)-\(sort)-\(reload)")
        }
        .pageBackground()
        .navigationTitle("班级")
        .navigationBarTitleDisplayMode(.inline)
        .toast($toast)
        .alert("班级密码", isPresented: $showPasswordDialog) {
            TextField("请输入班级加入密码", text: $password)
            Button("加入") {
                if let target = pendingPasswordClass {
                    doJoin(target, password: password)
                }
                pendingPasswordClass = nil
            }
            Button("取消", role: .cancel) { pendingPasswordClass = nil }
        }
        .alert("付费加入", isPresented: Binding(
            get: { paidTarget != nil },
            set: { if !$0 { paidTarget = nil } }
        )) {
            Button("确认支付") {
                if let target = paidTarget { payAndJoin(target) }
                paidTarget = nil
            }
            Button("取消", role: .cancel) { paidTarget = nil }
        } message: {
            Text("需支付 ¥\(Formatters.scoreText(paidTarget?.price))，确认支付？")
        }
    }

    private func join(_ cls: ClassItem) {
        switch cls.joinMode {
        case "PAID": paidTarget = cls
        case "PASSWORD": pendingPasswordClass = cls; password = ""; showPasswordDialog = true
        default: doJoin(cls)
        }
    }

    private func doJoin(_ cls: ClassItem, password: String? = nil) {
        Task {
            do {
                _ = try await env.repository.joinClass(cls.id ?? "", password: password)
                toast = "已加入"
                reload += 1
            } catch {
                toast = (error as? ApiError)?.errorDescription ?? "加入失败"
            }
        }
    }

    private func payAndJoin(_ cls: ClassItem) {
        Task {
            do {
                let order = try await env.repository.createOrder(bizType: "CLASS", bizId: cls.id ?? "")
                _ = try await env.repository.payOrder(order.id ?? "")
                _ = try await env.repository.joinClass(cls.id ?? "")
                toast = "已加入"
                reload += 1
            } catch {
                toast = (error as? ApiError)?.errorDescription ?? "加入失败"
            }
        }
    }

    private func joinModeText(_ mode: String?) -> String {
        switch mode {
        case "FREE": return "免费加入"
        case "PASSWORD": return "密码加入"
        case "PAID": return "付费加入"
        case "APPROVAL": return "审核加入"
        default: return "加入"
        }
    }
}

struct ExamGroupView: View {
    @EnvironmentObject var env: AppEnvironment
    @State private var collapsed: Set<String> = []

    var body: some View {
        RemoteContent(loader: { try await env.repository.examGroups() }, emptyCheck: { $0.isEmpty }) { groups in
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(groups) { group in
                        SectionCard {
                            Button {
                                let key = group.id ?? ""
                                if collapsed.contains(key) { collapsed.remove(key) } else { collapsed.insert(key) }
                            } label: {
                                HStack(alignment: .top) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(group.name ?? "").font(.system(size: 16, weight: .semibold)).foregroundColor(Tokens.textPrimary)
                                        Text("\((group.groupType == "ALL_PASS") ? "通关：全部通过" : "闯关：按顺序解锁") · 及格线 \(Formatters.scoreText(group.passScore))")
                                            .font(.system(size: 12)).foregroundColor(Tokens.textSecondary)
                                    }
                                    Spacer()
                                    if group.passed == true {
                                        TagPill(text: "已通关", fg: Tokens.success, bg: Tokens.successSoft)
                                    } else if (group.passedCount ?? 0) > 0 {
                                        TagPill(text: "\(group.passedCount ?? 0)/\(group.requiredCount ?? group.examCount ?? 0)", fg: Tokens.warning, bg: Tokens.warningSoft)
                                    } else {
                                        TagPill(text: "0/\(group.requiredCount ?? group.examCount ?? 0)")
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if !collapsed.contains(group.id ?? "") {
                                let items = group.items ?? []
                                if !items.isEmpty {
                                    VStack(spacing: 0) {
                                        ForEach(items) { item in
                                            HStack(spacing: 10) {
                                                Text("\(item.sortNo ?? 0)")
                                                    .font(.system(size: 12)).foregroundColor(Tokens.textSecondary)
                                                    .frame(width: 24, height: 24).background(Tokens.surfaceAlt).clipShape(Circle())
                                                VStack(alignment: .leading, spacing: 2) {
                                                    Text(item.examName ?? item.examId ?? "").font(.system(size: 14))
                                                    Text("及格 \(Formatters.scoreText(item.passScore))").font(.system(size: 11)).foregroundColor(Tokens.textSecondary)
                                                }
                                                Spacer()
                                                let tag = groupItemTag(item.status)
                                                TagPill(text: tag.0, fg: tag.1, bg: tag.2)
                                            }
                                            .padding(.vertical, 6)
                                        }
                                    }
                                    .padding(.top, 8)
                                } else {
                                    ProgressView(value: Double(group.completedCount ?? 0), total: Double(max(group.examCount ?? 1, 1)))
                                        .tint(Tokens.primary).padding(.top, 8)
                                    Text("共 \(group.examCount ?? 0) 场 · 已完成 \(group.completedCount ?? 0) 场")
                                        .font(.system(size: 12)).foregroundColor(Tokens.textSecondary).padding(.top, 4)
                                }
                            }
                        }
                    }
                }
                .padding(16)
            }
        }
        .pageBackground()
        .navigationTitle("考试组进度")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func groupItemTag(_ status: String?) -> (String, Color, Color) {
        switch (status ?? "").uppercased() {
        case "PASSED": return ("已通过", Tokens.success, Tokens.successSoft)
        case "FAILED": return ("未通过", Tokens.danger, Tokens.dangerSoft)
        case "AVAILABLE": return ("可参加", Tokens.primary, Tokens.primarySoft)
        case "LOCKED": return ("未解锁", Tokens.warning, Tokens.warningSoft)
        case "NOT_PUBLISHED": return ("成绩未发布", Tokens.warning, Tokens.warningSoft)
        default: return (status ?? "", Tokens.textSecondary, Tokens.surfaceAlt)
        }
    }
}

struct MemberView: View {
    @EnvironmentObject var env: AppEnvironment
    let pendingBizType: String?
    let pendingBizId: String?

    @State private var reload = 0
    @State private var toast: String?
    @State private var buyingId = ""
    @State private var payingId = ""
    @State private var cancelingId = ""
    @State private var handledPending = false

    init(pendingBizType: String? = nil, pendingBizId: String? = nil) {
        self.pendingBizType = pendingBizType
        self.pendingBizId = pendingBizId
    }

    var body: some View {
        RemoteContent(loader: {
            async let profile = env.repository.memberProfile()
            async let levels = env.repository.memberLevels()
            async let orders = env.repository.orders()
            return (try await profile, try await levels, try await orders)
        }) { data in
            let (profile, levels, orders) = data
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    SectionCard {
                        HStack(alignment: .center, spacing: 12) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("\(profile.realName ?? "我") · \(levelText(profile, levels: levels))")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundColor(Tokens.textPrimary)
                                if let expiry = profile.vipExpireAt, !expiry.isEmpty {
                                    Text("VIP 有效期至 \(formatTime(expiry))")
                                        .font(.system(size: 12))
                                        .foregroundColor(Tokens.textSecondary)
                                } else if let code = profile.levelCode, code != "BASIC" {
                                    Text("长期有效")
                                        .font(.system(size: 12))
                                        .foregroundColor(Tokens.textSecondary)
                                } else {
                                    Text("基础会员，购买等级享专属考试与练习")
                                        .font(.system(size: 12))
                                        .foregroundColor(Tokens.textSecondary)
                                }
                            }
                            Spacer(minLength: 0)
                            NavigationLink(value: Route.points) {
                                VStack(spacing: 2) {
                                    Text("\(profile.pointsBalance ?? profile.points ?? 0)")
                                        .font(.system(size: 22, weight: .bold))
                                        .foregroundColor(Tokens.textPrimary)
                                    Text("积分 ›")
                                        .font(.system(size: 12))
                                        .foregroundColor(Tokens.textSecondary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    NavigationLink(value: Route.points) {
                        SectionCard {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("积分中心")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(Tokens.textPrimary)
                                    Text("查看积分明细，使用积分参加练习或兑换会员")
                                        .font(.system(size: 12))
                                        .foregroundColor(Tokens.textSecondary)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Tokens.textTertiary)
                            }
                        }
                    }
                    .buttonStyle(.plain)

                    SectionHeader(title: "会员等级")
                    if levels.isEmpty {
                        EmptyStateView(text: "暂无在售等级")
                    } else {
                        ForEach(levels) { level in
                            SectionCard {
                                HStack(alignment: .top) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(level.name ?? "")
                                            .font(.system(size: 16, weight: .semibold))
                                            .foregroundColor(Tokens.textPrimary)
                                        Text("\(level.durationDays ?? 0) 天 · \(level.description ?? "")")
                                            .font(.system(size: 12))
                                            .foregroundColor(Tokens.textSecondary)
                                        if !level.benefitsText.isEmpty {
                                            Text(level.benefitsText)
                                                .font(.system(size: 12))
                                                .foregroundColor(Tokens.primary)
                                                .lineSpacing(3)
                                        }
                                    }
                                    Spacer(minLength: 0)
                                    Text("￥\(Formatters.scoreText(level.price))")
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundColor(Tokens.danger)
                                }
                                HStack {
                                    Button {
                                        buy(level)
                                    } label: {
                                        Text(buyingId == (level.id ?? level.code ?? "") ? "处理中…" : (profile.levelCode == level.code ? "续费" : "立即开通"))
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 18)
                                            .padding(.vertical, 8)
                                            .background(profile.levelCode == level.code ? Tokens.warning : Tokens.primary)
                                            .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(!buyingId.isEmpty)
                                    Spacer(minLength: 0)
                                }
                                .padding(.top, 8)
                            }
                        }
                    }

                    SectionHeader(title: "我的订单")
                    if orders.isEmpty {
                        EmptyStateView(text: "暂无订单")
                    } else {
                        ForEach(orders) { order in
                            SectionCard {
                                HStack(alignment: .top) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(bizText(order.bizType) + (order.bizType == "VIP" ? " / \(order.bizId ?? "")" : ""))
                                            .font(.system(size: 15, weight: .medium))
                                            .foregroundColor(Tokens.textPrimary)
                                        Text("\(order.orderNo ?? "") · \(formatTime(order.createdAt))")
                                            .font(.system(size: 11))
                                            .foregroundColor(Tokens.textSecondary)
                                    }
                                    Spacer(minLength: 0)
                                    VStack(alignment: .trailing, spacing: 4) {
                                        Text("￥\(Formatters.scoreText(order.amount))")
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundColor(Tokens.danger)
                                        TagPill(text: Formatters.orderStatusLabel(order.status), fg: orderTag(order.status).0, bg: orderTag(order.status).1)
                                    }
                                }
                                if order.status == "CREATED" {
                                    HStack(spacing: 10) {
                                        SecondaryButton(title: payingId == (order.id ?? "") ? "支付中…" : "继续支付") {
                                            pay(order)
                                        }
                                        SecondaryButton(title: cancelingId == (order.id ?? "") ? "取消中…" : "取消") {
                                            cancel(order)
                                        }
                                        Spacer(minLength: 0)
                                    }
                                    .padding(.top, 8)
                                }
                            }
                        }
                    }
                }
                .padding(16)
            }
        }
        .id(reload)
        .pageBackground()
        .navigationTitle("会员中心")
        .navigationBarTitleDisplayMode(.inline)
        .toast($toast)
        .task { await handlePendingOrder() }
    }

    private func levelText(_ profile: MemberProfile, levels: [MemberLevel]) -> String {
        if profile.levelCode == nil || profile.levelCode == "BASIC" { return "基础会员" }
        if let found = levels.first(where: { $0.code == profile.levelCode }) { return found.name ?? profile.levelCode ?? "会员" }
        return profile.levelName ?? profile.levelCode ?? "会员"
    }

    private func buy(_ level: MemberLevel) {
        guard buyingId.isEmpty, let code = level.code, !code.isEmpty else { return }
        buyingId = level.id ?? code
        Task { @MainActor in
            do {
                let order = try await env.repository.createOrder(bizType: "VIP", bizId: code)
                _ = try await env.repository.payOrder(order.id ?? "")
                toast = "\(level.name ?? "购买")成功"
                reload += 1
            } catch {
                toast = (error as? ApiError)?.errorDescription ?? "开通失败"
            }
            buyingId = ""
        }
    }

    private func pay(_ order: OrderItem) {
        guard let id = order.id, !id.isEmpty else { return }
        payingId = id
        Task { @MainActor in
            do {
                _ = try await env.repository.payOrder(id)
                toast = "支付成功"
                reload += 1
            } catch {
                toast = (error as? ApiError)?.errorDescription ?? "支付失败"
            }
            payingId = ""
        }
    }

    private func cancel(_ order: OrderItem) {
        guard let id = order.id, !id.isEmpty else { return }
        cancelingId = id
        Task { @MainActor in
            do {
                _ = try await env.repository.cancelOrder(id)
                toast = "订单已取消"
                reload += 1
            } catch {
                toast = (error as? ApiError)?.errorDescription ?? "取消失败"
            }
            cancelingId = ""
        }
    }

    @MainActor
    private func handlePendingOrder() async {
        guard !handledPending else { return }
        guard let bizType = pendingBizType, !bizType.isEmpty,
              let bizId = pendingBizId, !bizId.isEmpty else { return }
        handledPending = true
        do {
            let all = try await env.repository.orders()
            if all.contains(where: { $0.bizType == bizType && $0.bizId == bizId }) { return }
            let order = try await env.repository.createOrder(bizType: bizType, bizId: bizId)
            if order.status != "PAID" {
                _ = try await env.repository.payOrder(order.id ?? "")
            }
            toast = "支付成功"
            reload += 1
        } catch {
            toast = (error as? ApiError)?.errorDescription ?? "支付失败"
        }
    }

    private func formatTime(_ value: String?) -> String {
        guard let value = value, !value.isEmpty else { return "-" }
        return value.replacingOccurrences(of: "T", with: " ").prefix(16).description
    }

    private func bizText(_ biz: String?) -> String {
        switch biz {
        case "EXAM": return "考试订单"
        case "PRACTICE": return "练习订单"
        case "CLASS": return "班级订单"
        case "VIP": return "会员订单"
        default: return biz ?? "订单"
        }
    }

    private func orderTag(_ status: String?) -> (Color, Color) {
        switch status {
        case "PAID": return (Tokens.success, Tokens.successSoft)
        case "CREATED", "UNPAID", "PENDING": return (Tokens.warning, Tokens.warningSoft)
        case "REFUNDED": return (Tokens.danger, Tokens.dangerSoft)
        default: return (Tokens.textSecondary, Tokens.surfaceAlt)
        }
    }
}

struct NotificationView: View {
    @EnvironmentObject var env: AppEnvironment
    @Environment(\.openURL) private var openURL

    @State private var reload = 0
    @State private var toast: String?

    var body: some View {
        RemoteContent(
            loader: { try await env.repository.notifications() },
            emptyCheck: { $0.isEmpty },
            emptyText: "暂无通知"
        ) { list in
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(list) { item in
                        SectionCard(padding: 14) {
                            notificationContent(item)
                        }
                        .overlay(alignment: .leading) {
                            if item.read != true {
                                Rectangle()
                                    .fill(Tokens.primary)
                                    .frame(width: 3)
                            }
                        }
                    }
                }
                .padding(16)
            }
        }
        .id(reload)
        .pageBackground()
        .navigationTitle("消息通知")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("全部已读") {
                    Task { @MainActor in
                        _ = try? await env.repository.markAllNotificationsRead()
                        reload += 1
                    }
                }
                .font(.system(size: 13))
            }
        }
        .toast($toast)
    }

    @ViewBuilder
    private func notificationContent(_ item: NotificationItem) -> some View {
        let link = item.linkUrl ?? ""
        if !link.isEmpty && link.lowercased().hasPrefix("http") {
            Button {
                markRead(item, reloadList: true)
                if let url = URL(string: link) { openURL(url) }
            } label: {
                notificationRow(item, showChevron: true)
            }
            .buttonStyle(.plain)
        } else if !link.isEmpty {
            NavigationLink(value: notificationRoute(link)) {
                notificationRow(item, showChevron: true)
            }
            .buttonStyle(.plain)
            .simultaneousGesture(TapGesture().onEnded {
                markRead(item, reloadList: false)
            })
        } else {
            Button {
                markRead(item, reloadList: true)
            } label: {
                notificationRow(item, showChevron: false)
            }
            .buttonStyle(.plain)
        }
    }

    private func notificationRow(_ item: NotificationItem, showChevron: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 6) {
                if item.read != true {
                    Circle()
                        .fill(Tokens.danger)
                        .frame(width: 7, height: 7)
                        .padding(.top, 5)
                }
                Text(item.title ?? "")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Tokens.textPrimary)
                    .lineLimit(2)
                Spacer(minLength: 0)
                if let type = item.type, !type.isEmpty {
                    notificationTypePill(type)
                }
                if showChevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Tokens.textTertiary)
                        .padding(.top, 3)
                }
            }
            if let content = item.content, !content.isEmpty {
                Text(content)
                    .font(.system(size: 12))
                    .foregroundColor(Tokens.textSecondary)
                    .lineLimit(3)
            }
            if let created = item.createdAt, !created.isEmpty {
                Text(created)
                    .font(.system(size: 11))
                    .foregroundColor(Tokens.textTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func notificationTypePill(_ type: String) -> some View {
        switch type.uppercased() {
        case "APPEAL_RESULT":
            TagPill(text: "申诉", fg: Tokens.warning, bg: Tokens.warningSoft)
        case "EXAM_PUBLISH":
            TagPill(text: "考试", fg: Tokens.primary, bg: Tokens.primarySoft)
        case "SYSTEM":
            TagPill(text: "系统", fg: Tokens.slate, bg: Tokens.slateSoft)
        default:
            TagPill(text: "通知", fg: Tokens.textSecondary, bg: Tokens.surfaceAlt)
        }
    }

    private func notificationRoute(_ link: String) -> Route {
        let lower = link.lowercased()
        if lower.contains("practice") { return .practiceList }
        if lower.contains("member") { return .member }
        if lower.contains("score") { return .scores }
        if lower.contains("exam") { return .examList }
        return .notifications
    }

    private func markRead(_ item: NotificationItem, reloadList: Bool) {
        guard item.read != true else { return }
        Task { @MainActor in
            _ = try? await env.repository.markNotificationRead(item.id ?? "")
            if reloadList { reload += 1 }
        }
    }
}

// MARK: - 日历

struct CalendarView: View {
    @EnvironmentObject var env: AppEnvironment
    @State private var selectedDate: Date?
    @State private var pickDate = Date()
    @State private var showPicker = false
    @State private var toast: String?

    var body: some View {
        RemoteContent(loader: { try await env.repository.calendar() }, emptyCheck: { $0.isEmpty }, emptyText: "暂无考试安排") { list in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(selectedDate == nil ? "全部考试安排" : "\(dateKey(selectedDate!)) 的考试安排")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Tokens.textPrimary)
                        Spacer(minLength: 0)
                        SmallAction(text: selectedDate == nil ? "选择日期" : "看全部") {
                            if selectedDate == nil {
                                pickDate = Date()
                                showPicker = true
                            } else {
                                selectedDate = nil
                            }
                        }
                    }
                    let events = filtered(list)
                    if events.isEmpty {
                        EmptyStateView(text: "暂无考试安排")
                    } else {
                        ForEach(events) { item in
                            SectionCard {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(item.examName ?? item.title ?? "考试")
                                            .font(.system(size: 15, weight: .medium))
                                            .foregroundColor(Tokens.textPrimary)
                                        Text("\(formatTime(item.startTime)) ~ \(formatTime(item.endTime))")
                                            .font(.system(size: 12))
                                            .foregroundColor(Tokens.textSecondary)
                                    }
                                    Spacer(minLength: 0)
                                    if let status = item.status, !status.isEmpty {
                                        TagPill(text: status, fg: Tokens.primary, bg: Tokens.primarySoft)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(16)
                .onAppear { calendarCache = list }
            }
        }
        .pageBackground()
        .navigationTitle("考试日历")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("选择日期") { pickDate = Date(); showPicker = true }
                    .font(.system(size: 13))
            }
        }
        .sheet(isPresented: $showPicker) {
            NavigationStack {
                DatePicker("选择日期", selection: $pickDate, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .padding(16)
                    .navigationTitle("选择日期")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            Button("取消") { showPicker = false }
                        }
                        ToolbarItem(placement: .navigationBarTrailing) {
                            Button("确定") {
                                selectedDate = pickDate
                                showPicker = false
                                let key = dateKey(pickDate)
                                let count = filtered(calendarCache).filter { ($0.startTime ?? "").hasPrefix(key) || ($0.date ?? "").hasPrefix(key) }.count
                                toast = count > 0 ? "\(key) 有 \(count) 场考试" : "\(key) 无考试安排"
                            }
                        }
                    }
            }
        }
        .toast($toast)
    }

    @State private var calendarCache: [CalendarItem] = []

    private func filtered(_ list: [CalendarItem]) -> [CalendarItem] {
        guard let selected = selectedDate else { return list }
        let key = dateKey(selected)
        return list.filter { ($0.startTime ?? "").hasPrefix(key) || ($0.date ?? "").hasPrefix(key) }
    }

    private func dateKey(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private func formatTime(_ value: String?) -> String {
        guard let value = value, !value.isEmpty else { return "-" }
        return value.replacingOccurrences(of: "T", with: " ").prefix(16).description
    }
}

// MARK: - 申诉

struct AppealView: View {
    @EnvironmentObject var env: AppEnvironment

    var body: some View {
        RemoteContent(loader: { try await env.repository.appeals() }, emptyCheck: { $0.isEmpty }, emptyText: "暂无申诉记录，可从成绩页发起申诉") { list in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("如需申诉，请从“我的成绩”或“答题详情”中选择对应考试/题目发起，无需填写考试编号。")
                        .font(.system(size: 13))
                        .foregroundColor(Tokens.primary)
                        .lineSpacing(4)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Tokens.primarySoft)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    ForEach(list) { appeal in
                        SectionCard {
                            HStack {
                                Text(appeal.examName ?? "考试")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(Tokens.textPrimary)
                                Spacer()
                                TagPill(text: statusText(appeal.status), fg: statusTag(appeal.status).0, bg: statusTag(appeal.status).1)
                            }
                            Text(appeal.questionNo != nil ? "第 \(appeal.questionNo!) 题" : "整场考试")
                                .font(.system(size: 13))
                                .foregroundColor(Tokens.primary)
                                .padding(.top, 6)
                            if let stem = appeal.questionStem, !stem.isEmpty {
                                RichText(content: stem, fontSize: 13)
                                    .padding(.top, 4)
                            }
                            Text(appeal.reason ?? "")
                                .font(.system(size: 14))
                                .foregroundColor(Tokens.textPrimary)
                                .lineSpacing(4)
                                .padding(.top, 6)
                            if let reply = appeal.reply, !reply.isEmpty {
                                Text("回复：\(reply)")
                                    .font(.system(size: 13))
                                    .foregroundColor(Tokens.primary)
                                    .lineSpacing(4)
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Tokens.primarySoft)
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    .padding(.top, 8)
                            }
                            Text(formatTime(appeal.createdAt))
                                .font(.system(size: 11))
                                .foregroundColor(Tokens.textTertiary)
                                .padding(.top, 8)
                        }
                    }
                }
                .padding(12)
            }
        }
        .pageBackground()
        .navigationTitle("成绩申诉")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                NavigationLink("去成绩页申诉", value: Route.scores)
                    .font(.system(size: 13))
            }
        }
    }

    private func statusText(_ status: String?) -> String {
        switch status {
        case "APPROVED": return "已通过"
        case "REJECTED": return "已驳回"
        default: return "待审核"
        }
    }

    private func statusTag(_ status: String?) -> (Color, Color) {
        switch status {
        case "APPROVED": return (Tokens.success, Tokens.successSoft)
        case "REJECTED": return (Tokens.danger, Tokens.dangerSoft)
        default: return (Tokens.warning, Tokens.warningSoft)
        }
    }

    private func formatTime(_ value: String?) -> String {
        guard let value = value, !value.isEmpty else { return "" }
        return value.replacingOccurrences(of: "T", with: " ").prefix(16).description
    }
}

// MARK: - 人脸

struct FaceView: View {
    @EnvironmentObject var env: AppEnvironment
    @State private var status: FaceStatus?
    @State private var logs: [FaceLog] = []
    @State private var photoUrl = ""
    @State private var verifyPhotoUrl = ""
    @State private var examId = ""
    @State private var liveness = "PASS"
    @State private var showCollectPicker = false
    @State private var showVerifyPicker = false
    @State private var collectItem: PhotosPickerItem?
    @State private var verifyItem: PhotosPickerItem?
    @State private var loading = true
    @State private var uploading = false
    @State private var toast: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if loading {
                    LoadingView()
                } else if let status = status {
                    SectionCard {
                        KeyValueRow(label: "照片状态", value: status.photo?.status ?? (status.collected == true ? "已采集" : "未采集"))
                        KeyValueRow(label: "最近核验", value: status.latestVerify?.result ?? (status.verified == true ? "PASS" : "无"))
                        KeyValueRow(label: "是否必需", value: status.required == true ? "是" : "否")
                        if status.livenessRequired == true {
                            KeyValueRow(label: "活体检测", value: "需完成")
                        }
                        if let message = status.message, !message.isEmpty {
                            Text(message).font(.system(size: 12)).foregroundColor(Tokens.textSecondary)
                        }
                    }
                }

                SectionCard {
                    Text("照片采集").font(.system(size: 14, weight: .semibold))
                    HStack(spacing: 12) {
                        SecondaryButton(title: uploading ? "上传中…" : "拍照/选择照片") { showCollectPicker = true }
                            .disabled(uploading)
                        SecondaryButton(title: "提交采集") {
                            guard !photoUrl.isEmpty else { toast = "请先上传照片"; return }
                            Task {
                                do { _ = try await env.repository.faceCollect(photoUrl: photoUrl); toast = "已提交，等待审核"; await load() }
                                catch { toast = (error as? ApiError)?.errorDescription ?? "提交失败" }
                            }
                        }
                    }
                    .padding(.top, 8)
                    if let url = URL(string: photoUrl), !photoUrl.isEmpty {
                        AsyncImage(url: url) { image in image.resizable().scaledToFill() } placeholder: { Tokens.surfaceAlt }
                            .frame(maxWidth: .infinity).frame(height: 160)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .padding(.top, 8)
                    }
                }

                SectionCard {
                    Text("考前核验").font(.system(size: 14, weight: .semibold))
                    TextField("考试 ID（可选）", text: $examId)
                        .textFieldStyle(.roundedBorder)
                        .padding(.top, 8)
                    HStack(spacing: 12) {
                        SecondaryButton(title: uploading ? "上传中…" : "现场拍照/选择照片") { showVerifyPicker = true }
                            .disabled(uploading)
                    }
                    .padding(.top, 8)
                    if let url = URL(string: verifyPhotoUrl), !verifyPhotoUrl.isEmpty {
                        AsyncImage(url: url) { image in image.resizable().scaledToFill() } placeholder: { Tokens.surfaceAlt }
                            .frame(maxWidth: .infinity).frame(height: 160)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .padding(.top, 8)
                    }
                    HStack {
                        Text("活体检测").font(.system(size: 13)).foregroundColor(Tokens.textSecondary)
                        Picker("活体检测", selection: $liveness) {
                            Text("检测通过").tag("PASS")
                            Text("未通过").tag("FAIL")
                        }
                        .pickerStyle(.segmented)
                    }
                    .padding(.top, 8)
                    PrimaryButton(title: "开始核验") {
                        Task {
                            do {
                                _ = try await env.repository.faceVerify(FaceVerifyRequest(
                                    photoUrl: verifyPhotoUrl.isEmpty ? nil : verifyPhotoUrl,
                                    examId: examId.isEmpty ? nil : examId,
                                    livenessStatus: liveness
                                ))
                                toast = "已核验"
                                await load()
                            } catch {
                                toast = (error as? ApiError)?.errorDescription ?? "核验失败"
                            }
                        }
                    }
                    .padding(.top, 8)
                }

                SectionTitle("核验记录")
                if logs.isEmpty {
                    EmptyStateView(text: "暂无记录")
                } else {
                    SectionCard {
                        ForEach(logs) { log in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(log.result ?? "-").font(.system(size: 13))
                                    Text("\(log.verifiedAt ?? log.createdAt ?? "")" + ((log.livenessStatus?.isEmpty == false) ? " · 活体 \(log.livenessStatus!)" : ""))
                                        .font(.system(size: 11)).foregroundColor(Tokens.textSecondary)
                                }
                                Spacer()
                                Text(log.similarity.map { "\($0)%" } ?? "-").font(.system(size: 13)).foregroundColor(Tokens.primary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
            .padding(16)
        }
        .pageBackground()
        .navigationTitle("人脸核验")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .photosPicker(isPresented: $showCollectPicker, selection: $collectItem, matching: .images)
        .photosPicker(isPresented: $showVerifyPicker, selection: $verifyItem, matching: .images)
        .onChange(of: collectItem?.itemIdentifier) { _ in
            guard let item = collectItem else { return }
            upload(item) { photoUrl = $0 }
        }
        .onChange(of: verifyItem?.itemIdentifier) { _ in
            guard let item = verifyItem else { return }
            upload(item) { verifyPhotoUrl = $0 }
        }
        .toast($toast)
    }

    private func load() async {
        loading = true
        do {
            status = try await env.repository.faceStatus()
            logs = try await env.repository.faceLogs()
        } catch {
            toast = (error as? ApiError)?.errorDescription ?? "加载失败"
        }
        loading = false
    }

    private func upload(_ item: PhotosPickerItem, assign: @escaping (String) -> Void) {
        uploading = true
        Task {
            do {
                if let data = try await item.loadTransferable(type: Data.self) {
                    let resp = try await env.repository.faceUpload(data: data)
                    assign(resp.url ?? "")
                    toast = "照片已上传"
                }
            } catch {
                toast = (error as? ApiError)?.errorDescription ?? "上传失败"
            }
            uploading = false
        }
    }
}

struct DeviceView: View {
    @EnvironmentObject var env: AppEnvironment
    @State private var devices: [MemberDevice] = []
    @State private var loading = true
    @State private var toast: String?
    @State private var pendingUnbind: MemberDevice?
    @State private var showUnbind = false

    private let deviceId = TokenStore.deviceId()

    private var currentDevice: (name: String, type: String) {
        if let current = devices.first(where: { $0.current == true || $0.deviceId == deviceId }) {
            return (current.deviceName ?? "当前设备", current.deviceType ?? "MOBILE")
        }
        return ("当前 iOS 设备", "MOBILE")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "shield")
                        .font(.system(size: 18))
                        .foregroundColor(Tokens.primary)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("登录自动绑定设备")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Tokens.primary)
                        Text("当前设备会在登录时自动登记，无需手动输入设备编号。如发现陌生设备，可将其解绑。")
                            .font(.system(size: 12))
                            .foregroundColor(Color(hex: 0x5B7A96))
                            .lineSpacing(4)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Tokens.primarySoft)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text("当前设备")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.85))
                    Text(currentDevice.name)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.white)
                    Text("\(typeText(currentDevice.type)) · 已自动绑定")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.85))
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    LinearGradient(colors: [Tokens.primary, Color(hex: 0x3B82C4)], startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                SectionHeader(title: "已绑定设备")
                if loading {
                    LoadingView()
                } else if devices.isEmpty {
                    EmptyStateView(text: "暂无绑定设备，重新登录后会自动绑定")
                } else {
                    ForEach(devices, id: \.key) { device in
                        deviceCard(device)
                    }
                }
            }
            .padding(16)
        }
        .pageBackground()
        .navigationTitle("设备管理")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("刷新") { Task { await load() } }
                    .font(.system(size: 13))
            }
        }
        .toast($toast)
        .alert("解绑设备", isPresented: $showUnbind) {
            Button("确认解绑", role: .destructive) {
                if let device = pendingUnbind { unbind(device) }
                pendingUnbind = nil
            }
            Button("取消", role: .cancel) { pendingUnbind = nil }
        } message: {
            Text("确认解绑「\(pendingUnbind?.deviceName ?? "该设备")」？该设备上的登录状态将立即失效，下次登录会重新绑定。")
        }
        .task { await load() }
    }

    private func deviceCard(_ device: MemberDevice) -> some View {
        SectionCard(padding: 14) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Tokens.primarySoft)
                    Text(deviceIcon(device.deviceType))
                        .font(.system(size: 12))
                        .foregroundColor(Tokens.primary)
                }
                .frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(device.deviceName ?? "我的设备")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Tokens.textPrimary)
                        if device.current == true {
                            TagPill(text: "当前设备", fg: Tokens.success, bg: Tokens.successSoft)
                        }
                        if device.trusted == false {
                            TagPill(text: "未信任", fg: Tokens.warning, bg: Tokens.warningSoft)
                        }
                    }
                    Text("\(typeText(device.deviceType)) · 最近登录 \(formatTime(device.lastLoginAt))" + ((device.loginCount ?? 0) > 0 ? " · 登录 \(device.loginCount!) 次" : ""))
                        .font(.system(size: 11))
                        .foregroundColor(Tokens.textSecondary)
                }
                Spacer(minLength: 0)
                VStack(spacing: 6) {
                    if device.trusted == false {
                        SmallAction(text: "信任") { trust(device) }
                    }
                    SmallAction(text: "解绑", color: Tokens.danger) {
                        pendingUnbind = device
                        showUnbind = true
                    }
                }
            }
        }
    }

    private func load() async {
        loading = true
        do {
            devices = try await env.repository.devices()
        } catch {
            toast = (error as? ApiError)?.errorDescription ?? "设备列表加载失败"
        }
        loading = false
    }

    private func trust(_ device: MemberDevice) {
        guard let id = device.deviceId, !id.isEmpty else { return }
        Task { @MainActor in
            do {
                devices = try await env.repository.trustDevice(id)
                toast = "已信任该设备"
            } catch {
                toast = (error as? ApiError)?.errorDescription ?? "操作失败"
            }
        }
    }

    private func unbind(_ device: MemberDevice) {
        guard let id = device.deviceId, !id.isEmpty else { return }
        Task { @MainActor in
            do {
                let result = try await env.repository.unbindDevice(id)
                if let dict = result as? [String: Any], dict["current"] as? Bool == true {
                    env.session.clear()
                    return
                }
                toast = "已解绑，该设备登录状态已清除"
                await load()
            } catch {
                toast = (error as? ApiError)?.errorDescription ?? "解绑失败"
            }
        }
    }

    private func typeText(_ type: String?) -> String {
        switch (type ?? "").uppercased() {
        case "MOBILE": return "手机"
        case "TABLET": return "平板"
        case "PC": return "电脑"
        default: return "网页设备"
        }
    }

    private func deviceIcon(_ type: String?) -> String {
        switch (type ?? "").uppercased() {
        case "MOBILE": return "手机"
        case "TABLET": return "平板"
        default: return "电脑"
        }
    }

    private func formatTime(_ value: String?) -> String {
        guard let value = value, !value.isEmpty else { return "—" }
        return value.replacingOccurrences(of: "T", with: " ").prefix(16).description
    }
}
