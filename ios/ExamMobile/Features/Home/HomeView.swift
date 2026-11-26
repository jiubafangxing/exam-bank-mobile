import SwiftUI

private struct QuickLink: Identifiable {
    let id = UUID()
    let label: String
    let icon: String
    var route: Route? = nil
    var tab: MainTabValue? = nil
}

struct HomeView: View {
    @EnvironmentObject var env: AppEnvironment
    @Environment(\.openURL) private var openURL

    @State private var components: [HomeComponent] = []
    @State private var loading = true
    @State private var errorText = ""
    @State private var pushedRoute: Route?

    private var quickLinks: [QuickLink] {
        [
            QuickLink(label: "我的考试", icon: "list.bullet", tab: .exams),
            QuickLink(label: "在线练习", icon: "square.and.pencil", tab: .practice),
            QuickLink(label: "错题集", icon: "exclamationmark.triangle", route: .wrong),
            QuickLink(label: "班级", icon: "person.2", tab: .classes),
            QuickLink(label: "考试组", icon: "checkmark.seal", route: .examGroups),
            QuickLink(label: "排行榜", icon: "star", route: .ranking),
            QuickLink(label: "文章", icon: "doc.text", route: .articles),
            QuickLink(label: "教师风采", icon: "person.crop.circle", route: .teachers)
        ]
    }

    private var displayName: String { env.session.user?.displayName ?? "同学" }
    private var hasNav: Bool { components.contains { ($0.componentType ?? "").uppercased() == "NAV" } }

    private var dateText: String {
        let now = Date()
        let comps = Calendar.current.dateComponents([.month, .day, .weekday], from: now)
        let weekdays = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
        let index = max(0, min(6, (comps.weekday ?? 1) - 1))
        return "\(comps.month ?? 1)月\(comps.day ?? 1)日 · \(weekdays[index])"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                hero

                if loading {
                    LoadingView()
                } else if !errorText.isEmpty {
                    ErrorBanner(message: errorText)
                } else {
                    ForEach(Array(components.enumerated()), id: \.offset) { _, component in
                        HomeComponentView(
                            component: component,
                            openURL: { url in openURL(url) },
                            openRoute: { route in pushedRoute = route }
                        )
                    }
                }

                if !hasNav {
                    SectionHeader(title: "快捷入口")
                    SectionCard(padding: 12) {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 18) {
                            ForEach(Array(quickLinks.enumerated()), id: \.offset) { index, link in
                                let palette = Tokens.palette(index)
                                Button { open(link) } label: {
                                    VStack(spacing: 7) {
                                        IconTile(icon: link.icon, tint: palette.color, bg: palette.bg, size: 44, iconSize: 22)
                                        Text(link.label)
                                            .font(.system(size: 12))
                                            .foregroundColor(Tokens.textPrimary)
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                if !AppConfig.registrationUrl.isEmpty {
                    registrationCard
                }

                if !loading && components.isEmpty && errorText.isEmpty {
                    EmptyStateView(text: "暂无首页内容")
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 24)
        }
        .pageBackground()
        .navigationTitle("首页")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("我的考试") { env.selectedTab = .exams }
                    .font(.system(size: 13, weight: .medium))
            }
        }
        .navigationDestination(isPresented: Binding(
            get: { pushedRoute != nil },
            set: { if !$0 { pushedRoute = nil } }
        )) {
            if let pushedRoute = pushedRoute {
                RouteView(route: pushedRoute)
            }
        }
        .task { await load() }
    }

    private func open(_ link: QuickLink) {
        if let tab = link.tab {
            env.selectedTab = tab
        } else if let route = link.route {
            pushedRoute = route
        }
    }

    private var hero: some View {
        GradientHero {
            HStack {
                Text(dateText)
                    .font(.system(size: 12))
                    .foregroundColor(Tokens.textSecondary)
                Spacer()
                Text("在线考试平台")
                    .font(.system(size: 11))
                    .foregroundColor(Tokens.primaryDark)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Tokens.primarySoft)
                    .clipShape(Capsule())
            }
            Text("\(Formatters.greeting())，\(displayName)")
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(Tokens.textPrimary)
                .padding(.top, 10)
            Text("今天也要稳稳拿下每一道题")
                .font(.system(size: 13))
                .foregroundColor(Tokens.textSecondary)
                .padding(.top, 6)
            HStack(spacing: 10) {
                NavigationLink(value: Route.examList) {
                    Text("进入我的考试")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Tokens.onPrimary)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Tokens.primary)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                NavigationLink(value: Route.practiceList) {
                    Text("继续练习")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Tokens.primaryDark)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .overlay(Capsule().stroke(Tokens.primaryLine, lineWidth: 1))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 16)
        }
        .padding(.bottom, 2)
    }

    private var registrationCard: some View {
        SectionCard(padding: 14) {
            Button {
                var base = AppConfig.registrationUrl
                while base.hasSuffix("/") { base.removeLast() }
                if let url = URL(string: base + "/campaigns") { openURL(url) }
            } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("考试报名")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Tokens.textPrimary)
                        Text("查看招录公告、岗位与报名进度")
                            .font(.system(size: 13))
                            .foregroundColor(Tokens.textSecondary)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Tokens.textTertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func load() async {
        loading = true
        errorText = ""
        do {
            components = try await env.repository.home()
        } catch {
            errorText = (error as? ApiError)?.errorDescription ?? "首页加载失败"
        }
        loading = false
    }
}

private struct HomeComponentView: View {
    let component: HomeComponent
    let openURL: (URL) -> Void
    let openRoute: (Route) -> Void
    @EnvironmentObject var env: AppEnvironment

    private var type: String { (component.componentType ?? "").uppercased() }
    private var items: [HomeItem] {
        if let configured = component.config?.items, !configured.isEmpty { return configured }
        return component.items ?? []
    }

    var body: some View {
        Group {
            switch type {
            case "BANNER":
                if !items.isEmpty { BannerCarousel(items: items, onTap: openItem) }
            case "NAV":
                if !items.isEmpty { navSection }
            case "NOTICE":
                if let first = items.first { noticeSection(first) }
            case "HOT_EXAM":
                if !items.isEmpty { hotExamSection }
            case "ARTICLE", "TEACHER", "CLASS_RECOMMEND":
                if !items.isEmpty { contentSection }
            default:
                if !items.isEmpty { genericSection }
            }
        }
    }

    private var navSection: some View {
        SectionCard(padding: 12) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 18) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    let palette = Tokens.palette(index)
                    navCell(item, palette: palette)
                }
            }
        }
    }

    @ViewBuilder
    private func navCell(_ item: HomeItem, palette: Tokens.Palette) -> some View {
        let label = item.label ?? item.name ?? item.title ?? "入口"
        if let url = externalURL(item) {
            Button { openURL(url) } label: { navLabel(item, label: label, palette: palette) }
                .buttonStyle(.plain)
        } else if let route = routeFor(item, type: type) {
            NavigationLink(value: route) { navLabel(item, label: label, palette: palette) }
                .buttonStyle(.plain)
        } else {
            navLabel(item, label: label, palette: palette)
        }
    }

    private func navLabel(_ item: HomeItem, label: String, palette: Tokens.Palette) -> some View {
        VStack(spacing: 7) {
            IconTile(icon: iconFor(item.icon, label: label), tint: palette.color, bg: palette.bg, size: 44, iconSize: 22)
            Text(label)
                .font(.system(size: 12))
                .foregroundColor(Tokens.textPrimary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }

    private func noticeSection(_ item: HomeItem) -> some View {
        SectionCard(padding: 12) {
            Button {
                if let link = item.linkUrl ?? item.url, !link.isEmpty {
                    if link.lowercased().hasPrefix("http"), let url = URL(string: link) {
                        openURL(url)
                    } else if let route = routeForPath(link) {
                        openRoute(route)
                    }
                } else {
                    openRoute(.notifications)
                }
            } label: {
                HStack(spacing: 10) {
                    IconTile(icon: "speaker.wave.2.fill", tint: Tokens.amber, bg: Tokens.amberSoft, size: 34, iconSize: 16)
                    Text(item.title ?? item.name ?? "公告通知")
                        .font(.system(size: 13))
                        .foregroundColor(Color(hex: 0x7C4A03))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Text("查看")
                        .font(.system(size: 12))
                        .foregroundColor(Tokens.amber)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Tokens.amber)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .overlay(
            RoundedRectangle(cornerRadius: Tokens.cardRadius, style: .continuous)
                .stroke(Color(hex: 0xFDE7C7), lineWidth: 1)
        )
    }

    private var hotExamSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(
                title: component.title ?? "热门考试",
                actionLabel: "全部考试",
                action: { openRoute(.examList) }
            )
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                        Button { openRoute(.examList) } label: { HotExamCard(item: item) }
                            .buttonStyle(.plain)
                    }
                }
                .padding(.bottom, 2)
            }
        }
    }

    private var contentSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(
                title: component.title ?? defaultTitle,
                actionLabel: "查看更多",
                action: {
                    if type == "TEACHER" { openRoute(.teachers) }
                    else if type == "CLASS_RECOMMEND" { openRoute(.classes) }
                    else { openRoute(.articles) }
                }
            )
            SectionCard(padding: 14) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    contentRow(item, index: index)
                    if index < items.count - 1 { DividerLine() }
                }
            }
        }
    }

    private var genericSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(title: component.title ?? "更多内容")
            SectionCard(padding: 14) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    contentRow(item, index: index)
                    if index < items.count - 1 { DividerLine() }
                }
            }
        }
    }

    @ViewBuilder
    private func contentRow(_ item: HomeItem, index: Int) -> some View {
        if let route = routeFor(item, type: type) {
            NavigationLink(value: route) { contentRowLabel(item, index: index) }
                .buttonStyle(.plain)
        } else if let url = externalURL(item) {
            Button { openURL(url) } label: { contentRowLabel(item, index: index) }
                .buttonStyle(.plain)
        } else {
            contentRowLabel(item, index: index)
        }
    }

    private func contentRowLabel(_ item: HomeItem, index: Int) -> some View {
        HStack(spacing: 12) {
            if let cover = item.coverUrl ?? item.avatarUrl, let url = URL(string: cover) {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Tokens.surfaceAlt
                }
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else {
                let palette = Tokens.palette(index)
                IconTile(icon: typeIcon, tint: palette.color, bg: palette.bg, size: 64, iconSize: 24)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title ?? item.name ?? "")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Tokens.textPrimary)
                    .lineLimit(1)
                let sub = item.summary ?? item.intro ?? item.description ?? ""
                if !sub.isEmpty {
                    Text(sub)
                        .font(.system(size: 12))
                        .foregroundColor(Tokens.textSecondary)
                        .lineLimit(2)
                }
                if let meta = item.publishAt ?? item.createdAt, !meta.isEmpty {
                    Text(formatTime(meta))
                        .font(.system(size: 11))
                        .foregroundColor(Tokens.textTertiary)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Tokens.textTertiary)
        }
        .padding(.vertical, 9)
        .contentShape(Rectangle())
    }

    private var defaultTitle: String {
        switch type {
        case "TEACHER": return "教师风采"
        case "CLASS_RECOMMEND": return "推荐班级"
        default: return "精选内容"
        }
    }

    private var typeIcon: String {
        switch type {
        case "TEACHER": return "person.crop.circle"
        case "CLASS_RECOMMEND": return "person.2"
        default: return "doc.text"
        }
    }

    private func externalURL(_ item: HomeItem) -> URL? {
        let link = item.url ?? item.linkUrl ?? ""
        guard link.lowercased().hasPrefix("http") else { return nil }
        return URL(string: link)
    }

    private func openItem(_ item: HomeItem) {
        if let path = item.path, !path.isEmpty {
            if let route = routeForPath(path) { openRoute(route) }
            return
        }
        if let url = externalURL(item) {
            openURL(url)
            return
        }
        if let route = routeFor(item, type: type) { openRoute(route) }
    }
}

private struct BannerCarousel: View {
    let items: [HomeItem]
    let onTap: (HomeItem) -> Void
    @State private var index = 0

    var body: some View {
        TabView(selection: $index) {
            ForEach(Array(items.enumerated()), id: \.offset) { offset, item in
                Button { onTap(item) } label: {
                    ZStack(alignment: .bottomLeading) {
                        AsyncImage(url: URL(string: item.imageUrl ?? item.coverUrl ?? "")) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            Tokens.surfaceAlt
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 164)
                        .clipped()

                        LinearGradient(
                            colors: [
                                Color(hex: 0x081426).opacity(0.55),
                                Color(hex: 0x081426).opacity(0.08),
                                Color.clear
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )

                        VStack(alignment: .leading, spacing: 6) {
                            Text(item.tag ?? "推荐")
                                .font(.system(size: 11))
                                .foregroundColor(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3)
                                .background(Color.white.opacity(0.2))
                                .clipShape(Capsule())
                            Text(item.title ?? item.name ?? "")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(.white)
                                .lineLimit(1)
                            if let summary = item.summary, !summary.isEmpty {
                                Text(summary)
                                    .font(.system(size: 12))
                                    .foregroundColor(.white.opacity(0.9))
                                    .lineLimit(1)
                            }
                        }
                        .padding(18)
                    }
                    .frame(height: 164)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)
                .tag(offset)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: items.count > 1 ? .always : .never))
        .frame(height: 164)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .cardShadow()
        .task(id: items.count) {
            guard items.count > 1 else { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 4_500_000_000)
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 0.3)) {
                    index = (index + 1) % items.count
                }
            }
        }
    }
}

private struct HotExamCard: View {
    let item: HomeItem

    var body: some View {
        SectionCard(padding: 14) {
            TagPill(text: homeExamStatus(item.attemptStatus), fg: Tokens.primary, bg: Tokens.primarySoft)
            Text(item.title ?? item.name ?? "")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(Tokens.textPrimary)
                .lineLimit(2)
                .frame(minHeight: 42, alignment: .topLeading)
                .padding(.top, 9)
            Text(formatEpoch(item.startEpochMillis))
                .font(.system(size: 12))
                .foregroundColor(Tokens.textSecondary)
                .padding(.top, 6)
            Text(durationText(item.durationSeconds))
                .font(.system(size: 12))
                .foregroundColor(Tokens.textSecondary)
                .padding(.top, 2)
        }
        .frame(width: 220)
    }
}

private func homeExamStatus(_ status: String?) -> String {
    switch (status ?? "").uppercased() {
    case "IN_PROGRESS": return "进行中"
    case "SUBMITTED": return "已交卷"
    case "GRADED": return "已出分"
    case "ASSIGNED": return "待参加"
    default: return "待参加"
    }
}

private func formatEpoch(_ value: String?) -> String {
    guard let value = value, let ms = Double(value), ms > 0 else { return "时间待定" }
    let formatter = DateFormatter()
    formatter.dateFormat = "M月d日 HH:mm"
    return formatter.string(from: Date(timeIntervalSince1970: ms / 1000))
}

private func durationText(_ seconds: Int?) -> String {
    guard let seconds = seconds, seconds > 0 else { return "时长待定" }
    return "\(max(1, Int((Double(seconds) / 60).rounded()))) 分钟"
}

private func formatTime(_ value: String) -> String {
    value.replacingOccurrences(of: "T", with: " ").prefix(16).description
}

private func iconFor(_ icon: String?, label: String) -> String {
    if let icon = icon, !icon.isEmpty {
        let mapped: [String: String] = [
            "records-o": "list.bullet", "edit": "square.and.pencil",
            "warning-o": "exclamationmark.triangle", "friends-o": "person.2",
            "flag-o": "checkmark.seal", "bar-chart-o": "star",
            "newspaper-o": "doc.text", "user-o": "person.crop.circle",
            "home-o": "house", "apps-o": "square.grid.2x2",
            "manager-o": "person.crop.circle", "bell": "bell",
            "calendar-o": "calendar", "gem-o": "crown", "desktop-o": "desktopcomputer",
            "comment-o": "bubble.left", "bookmark-o": "bookmark",
            "chart-trending-o": "chart.line.uptrend.xyaxis", "analysis": "chart.bar"
        ]
        if let value = mapped[icon] { return value }
        if !icon.contains("-") { return icon }
    }
    if label.contains("考试组") { return "checkmark.seal" }
    if label.contains("错题") { return "exclamationmark.triangle" }
    if label.contains("练习") { return "square.and.pencil" }
    if label.contains("班级") { return "person.2" }
    if label.contains("排行") { return "star" }
    if label.contains("文章") || label.contains("内容") { return "doc.text" }
    if label.contains("教师") { return "person.crop.circle" }
    if label.contains("通知") { return "bell.fill" }
    if label.contains("日历") { return "calendar" }
    if label.contains("成绩") { return "star" }
    if label.contains("考试") { return "list.bullet" }
    if label.contains("报名") { return "paperplane.fill" }
    return "arrow.right"
}

private func routeFor(_ item: HomeItem, type: String) -> Route? {
    let normalizedType = type.uppercased()
    if normalizedType == "ARTICLE" {
        if let id = item.id, !id.isEmpty { return .article(id) }
        return .articles
    }
    if normalizedType == "TEACHER" { return .teachers }
    if normalizedType == "CLASS_RECOMMEND" { return .classes }
    if let path = item.path, !path.isEmpty { return routeForPath(path) }
    let label = (item.title ?? item.name ?? item.label ?? "").lowercased()
    if label.contains("考试组") { return .examGroups }
    if label.contains("错题") { return .wrong }
    if label.contains("排行") { return .ranking }
    if label.contains("班级") { return .classes }
    if label.contains("教师") { return .teachers }
    if label.contains("通知") { return .notifications }
    if label.contains("练习") { return .practiceList }
    if label.contains("文章") {
        if let id = item.id, !id.isEmpty { return .article(id) }
        return .articles
    }
    if label.contains("考试") { return .examList }
    return nil
}

private func routeForPath(_ path: String) -> Route? {
    let lower = path.lowercased()
    if let id = articleId(from: path) { return .article(id) }
    if lower.contains("wrong") { return .wrong }
    if lower.contains("practice/statistics") { return .practiceStats }
    if lower.contains("practice") { return .practiceList }
    if lower.contains("exam-group") || lower.contains("exam_group") || lower.contains("exam-groups") { return .examGroups }
    if lower.contains("ranking") { return .ranking }
    if lower.contains("class") { return .classes }
    if lower.contains("teacher") { return .teachers }
    if lower.contains("notification") { return .notifications }
    if lower.contains("calendar") { return .calendar }
    if lower.contains("score") { return .scores }
    if lower.contains("member/points") || lower.contains("points") { return .points }
    if lower.contains("member") { return .member }
    if lower.contains("analysis") { return .analysis }
    if lower.contains("device") { return .device }
    if lower.contains("appeal") { return .appeals }
    if lower.contains("article") { return .articles }
    if lower.contains("exam") { return .examList }
    if lower.isEmpty || lower == "/" { return .examList }
    return nil
}

private func articleId(from path: String) -> String? {
    let lower = path.lowercased()
    guard lower.contains("/articles/") else { return nil }
    let components = path.split(separator: "/")
    guard let last = components.last, !last.isEmpty else { return nil }
    return String(last)
}
