import Foundation
import Combine

final class AuthViewModel: ObservableObject {
    @Published var submitting = false
    @Published var meta: AuthMeta?
    @Published var toast: String?

    let session: Session
    let repository: CandidateRepository

    init(session: Session, repository: CandidateRepository) {
        self.session = session
        self.repository = repository
    }

    @MainActor
    func loadMeta() async {
        meta = try? await repository.meta()
    }

    @MainActor
    func login(_ username: String, _ password: String) async {
        guard !username.isEmpty, !password.isEmpty else { toast = "请输入账号和密码"; return }
        submitting = true
        defer { submitting = false }
        do {
            let resp = try await repository.login(username: username, password: password)
            guard let token = resp.token, let user = resp.user else { toast = "登录失败"; return }
            session.save(token: token, user: user)
            if resp.requiresTenantSelection == true && resp.tenantId == nil {
                session.requireTenantSelection(resp.tenants ?? [])
            } else if let alert = resp.deviceAlert, !(alert.message ?? "").isEmpty {
                session.pendingDeviceAlert = alert
            }
        } catch {
            toast = (error as? ApiError)?.errorDescription ?? "登录失败"
        }
    }

    @MainActor
    func smsLogin(phone: String, code: String) async {
        guard !phone.isEmpty, !code.isEmpty else { toast = "请输入手机号和验证码"; return }
        if phone.range(of: "^1\\d{10}$", options: .regularExpression) == nil {
            toast = "请输入正确手机号"
            return
        }
        submitting = true
        defer { submitting = false }
        do {
            let resp = try await repository.smsLogin(phone: phone, code: code)
            guard let token = resp.token, let user = resp.user else { toast = "登录失败"; return }
            session.save(token: token, user: user)
            if resp.requiresTenantSelection == true && resp.tenantId == nil {
                session.requireTenantSelection(resp.tenants ?? [])
            } else if let alert = resp.deviceAlert, !(alert.message ?? "").isEmpty {
                session.pendingDeviceAlert = alert
            }
        } catch {
            toast = (error as? ApiError)?.errorDescription ?? "登录失败"
        }
    }

    @MainActor
    func sendOtp(phone: String, scene: String = "login") async -> Bool {
        guard phone.range(of: "^1\\d{10}$", options: .regularExpression) != nil else {
            toast = "请输入正确手机号"
            return false
        }
        do {
            _ = try await repository.sendOtp(phone: phone, scene: scene)
            toast = "验证码已发送"
            return true
        } catch {
            toast = (error as? ApiError)?.errorDescription ?? "发送失败"
            return false
        }
    }

    @MainActor
    func register(username: String, password: String, realName: String, phone: String, confirm: String) async {
        guard !username.isEmpty, !password.isEmpty else { toast = "请输入账号和密码"; return }
        guard phone.range(of: "^1\\d{10}$", options: .regularExpression) != nil else { toast = "请输入正确手机号"; return }
        guard password == confirm else { toast = "两次密码不一致"; return }
        submitting = true
        defer { submitting = false }
        do {
            let resp = try await repository.register(username: username, password: password, realName: realName, phone: phone)
            guard let token = resp.token, let user = resp.user else { toast = "注册失败"; return }
            session.save(token: token, user: user)
            if resp.requiresTenantSelection == true && resp.tenantId == nil {
                session.requireTenantSelection(resp.tenants ?? [])
                return
            }
            toast = "注册成功"
        } catch {
            toast = (error as? ApiError)?.errorDescription ?? "注册失败"
        }
    }

    @MainActor
    func resetPassword(phone: String, code: String, newPassword: String) async -> Bool {
        guard !phone.isEmpty, !code.isEmpty, !newPassword.isEmpty else { toast = "请完整填写"; return false }
        guard phone.range(of: "^1\\d{10}$", options: .regularExpression) != nil else { toast = "请输入正确手机号"; return false }
        submitting = true
        defer { submitting = false }
        do {
            _ = try await repository.resetPassword(phone: phone, code: code, newPassword: newPassword)
            toast = "密码已重置，请登录"
            return true
        } catch {
            toast = (error as? ApiError)?.errorDescription ?? "重置失败"
            return false
        }
    }

    @MainActor
    func switchTenant(_ tenantId: String) async -> Bool {
        submitting = true
        defer { submitting = false }
        do {
            let resp = try await repository.switchTenant(tenantId: tenantId)
            guard let token = resp.token, let user = resp.user else { toast = "进入机构失败"; return false }
            session.save(token: token, user: user)
            session.finishTenantSelection()
            return true
        } catch {
            toast = (error as? ApiError)?.errorDescription ?? "进入机构失败"
            return false
        }
    }

    @MainActor
    func refreshMe() async {
        if let user = try? await repository.me() { session.updateUser(user) }
    }

    @MainActor
    func logout() {
        session.clear()
    }
}
