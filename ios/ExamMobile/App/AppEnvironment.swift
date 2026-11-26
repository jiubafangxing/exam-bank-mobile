import Foundation
import Combine

enum MainTabValue: Int, Hashable {
    case home, exams, practice, classes, profile
}

final class AppEnvironment: ObservableObject {
    let session: Session
    let repository: CandidateRepository
    @Published var selectedTab: MainTabValue = .home

    init() {
        let session = Session()
        self.session = session
        let client = ApiClient(
            tokenProvider: { TokenStore.readToken() },
            onUnauthorized: {
                DispatchQueue.main.async {
                    session.clear()
                }
            }
        )
        self.repository = CandidateRepository(client: client)
    }
}
