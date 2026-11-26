import Foundation
import SwiftUI

enum AuthRoute: Hashable {
    case sms
    case register
    case reset
}

struct AuthFlowView: View {
    @EnvironmentObject var env: AppEnvironment

    var body: some View {
        NavigationStack {
            LoginView(session: env.session, repository: env.repository)
                .navigationDestination(for: AuthRoute.self) { route in
                    switch route {
                    case .sms: SmsLoginView(session: env.session, repository: env.repository)
                    case .register: RegisterView(session: env.session, repository: env.repository)
                    case .reset: ResetPasswordView(session: env.session, repository: env.repository)
                    }
                }
        }
    }
}

struct AuthField: View {
    let title: String
    @Binding var text: String
    var secure: Bool = false
    var keyboard: UIKeyboardType = .default
    var icon: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 13))
                .foregroundColor(Tokens.textSecondary)
            HStack(spacing: 8) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(Tokens.textTertiary)
                        .frame(width: 18)
                }
                Group {
                    if secure {
                        SecureField("", text: $text)
                    } else {
                        TextField("", text: $text)
                            .keyboardType(keyboard)
                            .autocapitalization(.none)
                    }
                }
                .font(.system(size: 15))
            }
            .padding(12)
            .background(Tokens.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Tokens.border, lineWidth: 1)
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct LoginView: View {
    @StateObject private var vm: AuthViewModel
    @State private var username = ""
    @State private var password = ""

    init(session: Session, repository: CandidateRepository) {
        _vm = StateObject(wrappedValue: AuthViewModel(session: session, repository: repository))
    }

    var body: some View {
        ZStack {
            Tokens.background.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("考")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundColor(Tokens.primaryDark)
                            .frame(width: 52, height: 52)
                            .background(Tokens.surface)
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(Tokens.primaryLine, lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        Text("在线考试")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(Tokens.textPrimary)
                            .padding(.top, 8)
                        Text("考生端 · 随时查看考试与练习")
                            .font(.system(size: 14))
                            .foregroundColor(Tokens.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
                    .padding(.top, 56)
                    .padding(.bottom, 28)

                    SectionCard(padding: 20) {
                        AuthField(title: "用户名", text: $username, icon: "person.crop.circle")
                        AuthField(title: "密码", text: $password, secure: true, icon: "lock")
                            .padding(.top, 12)
                        PrimaryButton(title: "登录", loading: vm.submitting) {
                            Task { await vm.login(username, password) }
                        }
                        .padding(.top, 18)

                        HStack {
                            if vm.meta?.smsEnabled == true {
                                NavigationLink("短信登录", value: AuthRoute.sms)
                                Spacer()
                            }
                            NavigationLink("注册账号", value: AuthRoute.register)
                            Spacer()
                            if vm.meta?.smsEnabled == true {
                                NavigationLink("忘记密码", value: AuthRoute.reset)
                            }
                        }
                        .font(.system(size: 13))
                        .foregroundColor(Tokens.primaryDark)
                        .padding(.top, 14)
                    }
                    .padding(.horizontal, 20)

                    Spacer(minLength: 24)
                }
            }
        }
        .navigationBarHidden(true)
        .toast($vm.toast)
        .task { await vm.loadMeta() }
    }
}

struct SmsLoginView: View {
    @StateObject private var vm: AuthViewModel
    @State private var phone = ""
    @State private var code = ""
    @State private var countdown = 0
    @Environment(\.dismiss) private var dismiss

    init(session: Session, repository: CandidateRepository) {
        _vm = StateObject(wrappedValue: AuthViewModel(session: session, repository: repository))
    }

    var body: some View {
        ScrollView {
            SectionCard {
                AuthField(title: "手机号", text: $phone, keyboard: .phonePad, icon: "phone")
                HStack(alignment: .bottom, spacing: 10) {
                    AuthField(title: "验证码", text: $code, keyboard: .numberPad, icon: "message")
                    Button(countdown > 0 ? "\(countdown)s" : "发送验证码") {
                        Task {
                            guard countdown == 0 else { return }
                            if await vm.sendOtp(phone: phone, scene: "login") {
                                await runCountdown()
                            }
                        }
                    }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(countdown > 0 ? Tokens.textTertiary : Tokens.primary)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .background(countdown > 0 ? Tokens.surfaceAlt : Tokens.primarySoft)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .disabled(countdown > 0)
                }
                .padding(.top, 12)
                PrimaryButton(title: "登录", loading: vm.submitting) {
                    Task { await vm.smsLogin(phone: phone, code: code) }
                }
                .padding(.top, 18)
                Button("密码登录") { dismiss() }
                    .font(.system(size: 13))
                    .foregroundColor(Tokens.primary)
                    .padding(.top, 14)
            }
            .padding(16)
        }
        .pageBackground()
        .navigationTitle("短信登录")
        .navigationBarTitleDisplayMode(.inline)
        .toast($vm.toast)
    }

    private func runCountdown() async {
        countdown = 60
        while countdown > 0 {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            countdown -= 1
        }
    }
}

struct RegisterView: View {
    @StateObject private var vm: AuthViewModel
    @State private var username = ""
    @State private var password = ""
    @State private var confirm = ""
    @State private var realName = ""
    @State private var phone = ""
    @Environment(\.dismiss) private var dismiss

    init(session: Session, repository: CandidateRepository) {
        _vm = StateObject(wrappedValue: AuthViewModel(session: session, repository: repository))
    }

    var body: some View {
        ScrollView {
            SectionCard {
                AuthField(title: "用户名", text: $username, icon: "person.crop.circle")
                AuthField(title: "姓名", text: $realName, icon: "person")
                    .padding(.top, 12)
                AuthField(title: "手机号", text: $phone, keyboard: .phonePad, icon: "phone")
                    .padding(.top, 12)
                AuthField(title: "密码", text: $password, secure: true, icon: "lock")
                    .padding(.top, 12)
                AuthField(title: "确认密码", text: $confirm, secure: true, icon: "lock")
                    .padding(.top, 12)
                PrimaryButton(title: "注册", loading: vm.submitting) {
                    Task { await vm.register(username: username, password: password, realName: realName, phone: phone, confirm: confirm) }
                }
                .padding(.top, 18)
                Button("已有账号？去登录") { dismiss() }
                    .font(.system(size: 13))
                    .foregroundColor(Tokens.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 14)
            }
            .padding(16)
        }
        .pageBackground()
        .navigationTitle("注册")
        .navigationBarTitleDisplayMode(.inline)
        .toast($vm.toast)
    }
}

struct ResetPasswordView: View {
    @StateObject private var vm: AuthViewModel
    @State private var phone = ""
    @State private var code = ""
    @State private var password = ""
    @State private var countdown = 0
    @Environment(\.dismiss) private var dismiss

    init(session: Session, repository: CandidateRepository) {
        _vm = StateObject(wrappedValue: AuthViewModel(session: session, repository: repository))
    }

    var body: some View {
        ScrollView {
            SectionCard {
                AuthField(title: "手机号", text: $phone, keyboard: .phonePad, icon: "phone")
                HStack(alignment: .bottom, spacing: 10) {
                    AuthField(title: "验证码", text: $code, keyboard: .numberPad, icon: "message")
                    Button(countdown > 0 ? "\(countdown)s" : "发送验证码") {
                        Task {
                            guard countdown == 0 else { return }
                            if await vm.sendOtp(phone: phone, scene: "reset") {
                                await runCountdown()
                            }
                        }
                    }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(countdown > 0 ? Tokens.textTertiary : Tokens.primary)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .background(countdown > 0 ? Tokens.surfaceAlt : Tokens.primarySoft)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .disabled(countdown > 0)
                }
                .padding(.top, 12)
                AuthField(title: "新密码", text: $password, secure: true, icon: "lock")
                    .padding(.top, 12)
                PrimaryButton(title: "重置密码", loading: vm.submitting) {
                    Task {
                        if await vm.resetPassword(phone: phone, code: code, newPassword: password) {
                            vm.session.clear()
                            dismiss()
                        }
                    }
                }
                .padding(.top, 18)
            }
            .padding(16)
        }
        .pageBackground()
        .navigationTitle("重置密码")
        .navigationBarTitleDisplayMode(.inline)
        .toast($vm.toast)
    }

    private func runCountdown() async {
        countdown = 60
        while countdown > 0 {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            countdown -= 1
        }
    }
}

struct TenantSelectionView: View {
    @EnvironmentObject var env: AppEnvironment
    @StateObject private var vm: AuthViewModel
    @State private var submittingId = ""

    init(session: Session, repository: CandidateRepository) {
        _vm = StateObject(wrappedValue: AuthViewModel(session: session, repository: repository))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if env.session.pendingTenants.isEmpty {
                        Text("当前账号尚未加入任何机构，请联系机构管理员邀请。")
                            .font(.system(size: 13))
                            .foregroundColor(Tokens.textSecondary)
                            .lineSpacing(5)
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Tokens.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    } else {
                        SectionCard(padding: 0) {
                            ForEach(Array(env.session.pendingTenants.enumerated()), id: \.offset) { index, tenant in
                                Button {
                                    guard submittingId.isEmpty else { return }
                                    submittingId = tenant.tenantId ?? ""
                                    Task {
                                        _ = await vm.switchTenant(tenant.tenantId ?? "")
                                        submittingId = ""
                                    }
                                } label: {
                                    HStack(spacing: 12) {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(tenant.tenantName ?? "机构")
                                                .font(.system(size: 16, weight: .medium))
                                                .foregroundColor(Tokens.textPrimary)
                                            Text(tenant.tenantCode ?? "")
                                                .font(.system(size: 12))
                                                .foregroundColor(Tokens.textSecondary)
                                        }
                                        Spacer(minLength: 0)
                                        if submittingId == (tenant.tenantId ?? "") {
                                            ProgressView().tint(Tokens.primary)
                                        } else {
                                            Image(systemName: "chevron.right")
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundColor(Tokens.textTertiary)
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 14)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                if index < env.session.pendingTenants.count - 1 { DividerLine() }
                            }
                        }
                    }
                    Button("退出登录") {
                        Task {
                            _ = try? await env.repository.logout()
                            env.session.clear()
                        }
                    }
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(Tokens.primary)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(Tokens.primarySoft)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .padding(.top, 8)
                }
                .padding(16)
            }
            .pageBackground()
            .navigationTitle("选择机构")
            .navigationBarTitleDisplayMode(.inline)
            .toast($vm.toast)
        }
    }
}
