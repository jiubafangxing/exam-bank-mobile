import Foundation
import Combine

/// 会话状态（ObservableObject）。令牌与用户信息存 Keychain。
final class Session: ObservableObject {
    @Published private(set) var user: User?
    @Published private(set) var loggedIn: Bool
    @Published var needsTenantSelection: Bool = false
    @Published var pendingTenants: [TenantMembership] = []
    @Published var pendingDeviceAlert: DeviceAlert?

    init() {
        self.user = TokenStore.readUser()
        self.loggedIn = TokenStore.readToken() != nil
    }

    func save(token: String, user: User) {
        TokenStore.saveToken(token)
        TokenStore.saveUser(user)
        self.user = user
        self.loggedIn = true
    }

    func updateUser(_ user: User) {
        TokenStore.saveUser(user)
        self.user = user
    }

    func requireTenantSelection(_ tenants: [TenantMembership]) {
        self.pendingTenants = tenants
        self.needsTenantSelection = true
    }

    func finishTenantSelection() {
        self.needsTenantSelection = false
        self.pendingTenants = []
    }

    func clear() {
        TokenStore.clear()
        self.user = nil
        self.loggedIn = false
        self.needsTenantSelection = false
        self.pendingTenants = []
        self.pendingDeviceAlert = nil
    }
}
