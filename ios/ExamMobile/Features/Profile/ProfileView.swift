import SwiftUI

struct ProfileView: View {
    @ObservedObject var session: Session
    @EnvironmentObject var env: AppEnvironment
    @State private var showLogout = false

    private var displayName: String { session.user?.displayName ?? "同学" }
    private var username: String { session.user?.username ?? "在线考试学员" }
    private var realName: String { session.user?.realName ?? "" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                SectionCard {
                    HStack(spacing: 16) {
                        ZStack {
                            Circle().fill(Tokens.primary)
                            Text(String(displayName.prefix(1)))
                                .font(.system(size: 24, weight: .bold))
                                .foregroundColor(.white)
                        }
                        .frame(width: 56, height: 56)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(username)
                                .font(.system(size: 17, weight: .bold))
                                .foregroundColor(Tokens.textPrimary)
                            Text(realName)
                                .font(.system(size: 13))
                                .foregroundColor(Tokens.textSecondary)
                        }
                        Spacer(minLength: 0)
                    }
                }

                SectionCard(padding: 0) {
                    profileRow("我的成绩", icon: "chart.line.uptrend.xyaxis", route: .scores)
                    DividerLine().padding(.leading, 48)
                    profileRow("成绩申诉", icon: "bubble.left", route: .appeals)
                    DividerLine().padding(.leading, 48)
                    profileRow("考试日历", icon: "calendar", route: .calendar)
                    DividerLine().padding(.leading, 48)
                    profileRow("消息通知", icon: "bell", route: .notifications)
                    DividerLine().padding(.leading, 48)
                    profileTabRow("在线练习", icon: "square.and.pencil", tab: .practice)
                    DividerLine().padding(.leading, 48)
                    profileRow("我的错题集", icon: "bookmark", route: .wrong)
                    DividerLine().padding(.leading, 48)
                    profileRow("考试组进度", icon: "flag", route: .examGroups)
                    DividerLine().padding(.leading, 48)
                    profileRow("会员中心", icon: "crown", route: .member)
                    DividerLine().padding(.leading, 48)
                    profileRow("个人分析", icon: "chart.bar", route: .analysis)
                    DividerLine().padding(.leading, 48)
                    profileRow("设备管理", icon: "desktopcomputer", route: .device)
                }

                SectionCard(padding: 0) {
                    profileRow("修改密码", icon: "lock", route: .resetPassword)
                }

                Button { showLogout = true } label: {
                    Text("退出登录")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Tokens.danger)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 16)
                .padding(.top, 12)
            }
            .padding(.horizontal, Tokens.pagePadding)
            .padding(.top, 10)
            .padding(.bottom, 24)
        }
        .pageBackground()
        .navigationTitle("个人中心")
        .navigationBarTitleDisplayMode(.inline)
        .alert("退出登录", isPresented: $showLogout) {
            Button("退出", role: .destructive) {
                Task {
                    _ = try? await env.repository.logout()
                    session.clear()
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("确认退出当前账号？")
        }
    }

    private func profileTabRow(_ title: String, icon: String, tab: MainTabValue) -> some View {
        Button { env.selectedTab = tab } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 17))
                    .foregroundColor(Tokens.primary)
                    .frame(width: 24)
                Text(title)
                    .font(.system(size: 15))
                    .foregroundColor(Tokens.textPrimary)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Tokens.textTertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func profileRow(_ title: String, icon: String, route: Route) -> some View {
        NavigationLink(value: route) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 17))
                    .foregroundColor(Tokens.primary)
                    .frame(width: 24)
                Text(title)
                    .font(.system(size: 15))
                    .foregroundColor(Tokens.textPrimary)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Tokens.textTertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
