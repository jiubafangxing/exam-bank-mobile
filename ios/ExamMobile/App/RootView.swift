import SwiftUI
import Combine

struct RootView: View {
    @StateObject private var env = AppEnvironment()

    var body: some View {
        RootGate(session: env.session)
            .environmentObject(env)
    }
}

/// 观察 Session，登录态/机构选择变化时切换根界面。
private struct RootGate: View {
    @ObservedObject var session: Session
    @EnvironmentObject var env: AppEnvironment
    @State private var alertDevice: DeviceAlert?

    var body: some View {
        Group {
            if !session.loggedIn {
                AuthFlowView()
            } else if session.needsTenantSelection {
                TenantSelectionView(session: env.session, repository: env.repository)
            } else {
                MainTabView()
            }
        }
        .onReceive(session.$pendingDeviceAlert.compactMap { $0 }) { alert in
            alertDevice = alert
        }
        .alert(alertDevice?.newDevice == true ? "新设备登录提醒" : "设备信任提醒", isPresented: Binding(
            get: { alertDevice != nil },
            set: { if !$0 { alertDevice = nil; session.pendingDeviceAlert = nil } }
        )) {
            Button("这是我本人") {
                if let deviceId = alertDevice?.deviceId, !deviceId.isEmpty {
                    Task { _ = try? await env.repository.trustDevice(deviceId) }
                }
                alertDevice = nil
                session.pendingDeviceAlert = nil
            }
            Button("稍后处理", role: .cancel) {
                alertDevice = nil
                session.pendingDeviceAlert = nil
            }
        } message: {
            Text(alertDevice?.message ?? "")
        }
    }
}

struct MainTabView: View {
    @EnvironmentObject var env: AppEnvironment

    private let items: [(tab: MainTabValue, label: String, icon: String)] = [
        (.home, "首页", "house"),
        (.exams, "考试", "list.bullet.rectangle"),
        (.practice, "练习", "square.and.pencil"),
        (.classes, "班级", "person.2"),
        (.profile, "我的", "person")
    ]

    var body: some View {
        ZStack(alignment: .bottom) {
            content
                .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 62) }
            tabBar
        }
        .tint(Tokens.primary)
    }

    @ViewBuilder
    private var content: some View {
        switch env.selectedTab {
        case .home:
            NavigationStack { HomeView().appRoutes() }
        case .exams:
            NavigationStack { ExamListView().appRoutes() }
        case .practice:
            NavigationStack { PracticeListView().appRoutes() }
        case .classes:
            NavigationStack { ClassView().appRoutes() }
        case .profile:
            NavigationStack { ProfileView(session: env.session).appRoutes() }
        }
    }

    private var tabBar: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Tokens.border)
                .frame(height: 1)
            HStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    Button {
                        env.selectedTab = item.tab
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: env.selectedTab == item.tab ? item.icon + ".fill" : item.icon)
                                .font(.system(size: 21, weight: env.selectedTab == item.tab ? .semibold : .regular))
                            Text(item.label)
                                .font(.system(size: 11, weight: env.selectedTab == item.tab ? .bold : .regular))
                        }
                        .foregroundColor(env.selectedTab == item.tab ? Tokens.primaryDark : Tokens.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 2)
            .background(Tokens.surface)
        }
        .background(Tokens.surface)
    }
}
