import SwiftUI

struct PointsCenterView: View {
    @EnvironmentObject var env: AppEnvironment
    @State private var profile = PointsProfile()
    @State private var logs: [PointsLog] = []
    @State private var page = 1
    @State private var total = 0
    @State private var loading = true
    @State private var loadingMore = false
    @State private var redeeming = false
    @State private var showRedeem = false
    @State private var toast: String?
    @State private var errorText = ""

    private let pageSize = 20

    private var canRedeem: Bool {
        guard let redeem = profile.redeem, redeem.enabled == true else { return false }
        return (profile.pointsBalance ?? 0) >= (redeem.cost ?? 0)
    }

    private var redeemButtonText: String {
        guard let redeem = profile.redeem, redeem.enabled == true else { return "暂未开放兑换" }
        if (profile.pointsBalance ?? 0) < (redeem.cost ?? 0) { return "积分不足" }
        return "立即兑换 \(redeem.days ?? 0) 天\(redeem.levelName ?? "会员")"
    }

    private var hasMore: Bool { logs.count < total }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if loading {
                    LoadingView()
                } else if !errorText.isEmpty {
                    ErrorBanner(message: errorText)
                } else {
                    balanceCard
                    redeemCard
                    SectionHeader(title: "积分规则")
                    SectionCard {
                        KeyValueRow(label: "完成一次练习", value: "+\(profile.rules?.practiceComplete ?? 0) 积分")
                        KeyValueRow(label: "练习全部答对", value: "额外 +\(profile.rules?.practicePerfect ?? 0) 积分")
                        KeyValueRow(label: "每日练习上限", value: "\(profile.rules?.practiceDailyLimit ?? 0) 积分")
                        Text("积分可用于参加积分练习、兑换会员；积分明细可在下方查看。")
                            .font(.system(size: 12))
                            .foregroundColor(Tokens.textSecondary)
                            .lineSpacing(4)
                            .padding(.top, 6)
                    }
                    SectionHeader(title: "积分明细")
                    if logs.isEmpty {
                        EmptyStateView(text: "暂无积分记录")
                    } else {
                        SectionCard(padding: 0) {
                            ForEach(Array(logs.enumerated()), id: \.offset) { index, item in
                                HStack(alignment: .top, spacing: 10) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(item.sourceName ?? "积分变动")
                                            .font(.system(size: 14, weight: .medium))
                                            .foregroundColor(Tokens.textPrimary)
                                        Text("\(item.remark ?? "") · \(formatTime(item.createdAt))")
                                            .font(.system(size: 11))
                                            .foregroundColor(Tokens.textSecondary)
                                    }
                                    Spacer(minLength: 0)
                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text("\((item.changeAmount ?? 0) >= 0 ? "+" : "")\(Formatters.scoreText(item.changeAmount))")
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundColor((item.changeAmount ?? 0) >= 0 ? Tokens.success : Tokens.danger)
                                        Text("余额 \(Formatters.scoreText(item.balanceAfter))")
                                            .font(.system(size: 11))
                                            .foregroundColor(Tokens.textTertiary)
                                    }
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                                if index < logs.count - 1 { DividerLine().padding(.horizontal, 16) }
                            }
                        }
                        if hasMore {
                            SecondaryButton(title: loadingMore ? "加载中…" : "加载更多") {
                                loadMore()
                            }
                            .padding(.top, 8)
                        }
                    }
                }
            }
            .padding(16)
        }
        .pageBackground()
        .navigationTitle("我的积分")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                NavigationLink("会员中心", value: Route.member)
                    .font(.system(size: 13))
            }
        }
        .toast($toast)
        .alert("确认兑换", isPresented: $showRedeem) {
            Button("确认") { redeem() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("确认消耗 \(profile.redeem?.cost ?? 0) 积分，兑换 \(profile.redeem?.days ?? 0) 天\(profile.redeem?.levelName ?? "会员")？")
        }
        .task { await load() }
    }

    private var balanceCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("当前积分")
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.85))
            Text("\(profile.pointsBalance ?? 0)")
                .font(.system(size: 38, weight: .bold))
                .foregroundColor(.white)
            HStack(spacing: 18) {
                Text("累计获得 \(profile.totalEarned ?? 0)")
                Text("累计使用 \(profile.totalSpent ?? 0)")
            }
            .font(.system(size: 12))
            .foregroundColor(.white.opacity(0.85))
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [Tokens.primary, Color(hex: 0x3B82C4)], startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var redeemCard: some View {
        SectionCard {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("积分兑换会员")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(Tokens.textPrimary)
                    Text(profile.redeem?.description ?? "暂无可兑换会员")
                        .font(.system(size: 12))
                        .foregroundColor(Tokens.textSecondary)
                }
                Spacer(minLength: 0)
                TagPill(text: "\(profile.redeem?.cost ?? 0) 积分", fg: Tokens.warning, bg: Tokens.warningSoft)
            }
            PrimaryButton(title: redeemButtonText, loading: redeeming, enabled: canRedeem) {
                showRedeem = true
            }
            .padding(.top, 12)
        }
    }

    private func load() async {
        loading = true
        errorText = ""
        do {
            async let p = env.repository.pointsProfile()
            async let l = env.repository.pointsLogs(pageNo: 1, pageSize: pageSize)
            profile = try await p
            let pageData = try await l
            logs = pageData.list ?? []
            total = pageData.total ?? logs.count
            page = 1
        } catch {
            errorText = (error as? ApiError)?.errorDescription ?? "积分数据加载失败"
        }
        loading = false
    }

    private func loadMore() {
        guard hasMore, !loadingMore else { return }
        loadingMore = true
        Task { @MainActor in
            do {
                let next = page + 1
                let data = try await env.repository.pointsLogs(pageNo: next, pageSize: pageSize)
                logs.append(contentsOf: data.list ?? [])
                total = data.total ?? total
                page = next
            } catch {
                toast = (error as? ApiError)?.errorDescription ?? "加载失败"
            }
            loadingMore = false
        }
    }

    private func redeem() {
        guard canRedeem, !redeeming else { return }
        redeeming = true
        Task { @MainActor in
            do {
                let result = try await env.repository.redeemVipByPoints()
                let message = (result as? [String: Any])?["message"] as? String
                toast = message ?? "兑换成功"
                await load()
            } catch {
                toast = (error as? ApiError)?.errorDescription ?? "兑换失败"
            }
            redeeming = false
        }
    }

    private func formatTime(_ value: String?) -> String {
        guard let value = value, !value.isEmpty else { return "" }
        return value.replacingOccurrences(of: "T", with: " ").prefix(16).description
    }
}
