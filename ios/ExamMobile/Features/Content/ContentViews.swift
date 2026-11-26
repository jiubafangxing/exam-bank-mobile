import SwiftUI

struct ArticleListView: View {
    @EnvironmentObject var env: AppEnvironment
    @State private var articles: [Article] = []
    @State private var categories: [ArticleCategory] = []
    @State private var keyword = ""
    @State private var categoryId = ""
    @State private var loading = true
    @State private var errorText = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 14))
                        .foregroundColor(Tokens.textTertiary)
                    TextField("搜索文章", text: $keyword)
                        .font(.system(size: 13))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Tokens.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                if !categories.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            FilterChip(title: "全部", selected: categoryId.isEmpty) {
                                categoryId = ""
                            }
                            ForEach(categories) { category in
                                FilterChip(title: category.name ?? "", selected: categoryId == (category.id ?? "")) {
                                    categoryId = category.id ?? ""
                                }
                            }
                        }
                    }
                }

                if loading {
                    LoadingView()
                } else if !errorText.isEmpty {
                    ErrorBanner(message: errorText)
                } else {
                    let visible = filteredArticles
                    if visible.isEmpty {
                        EmptyStateView(text: "暂无文章")
                    } else {
                        ForEach(visible) { article in
                            NavigationLink(value: Route.article(article.id ?? "")) {
                                SectionCard {
                                    HStack(spacing: 12) {
                                        if let cover = article.coverUrl, let url = URL(string: cover) {
                                            AsyncImage(url: url) { image in
                                                image.resizable().scaledToFill()
                                            } placeholder: {
                                                Tokens.surfaceAlt
                                            }
                                            .frame(width: 64, height: 64)
                                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        }
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(article.title ?? "")
                                                .font(.system(size: 15, weight: .semibold))
                                                .foregroundColor(Tokens.textPrimary)
                                                .lineLimit(2)
                                            if let summary = article.summary ?? article.category, !summary.isEmpty {
                                                Text(summary)
                                                    .font(.system(size: 12))
                                                    .foregroundColor(Tokens.textSecondary)
                                                    .lineLimit(2)
                                            }
                                            HStack(spacing: 8) {
                                                if let publishAt = article.publishAt ?? article.createdAt {
                                                    Text(formatTime(publishAt))
                                                }
                                                if let views = article.viewCount {
                                                    Text("浏览 \(views)")
                                                }
                                            }
                                            .font(.system(size: 11))
                                            .foregroundColor(Tokens.textTertiary)
                                        }
                                        Spacer(minLength: 0)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(16)
        }
        .pageBackground()
        .navigationTitle("文章中心")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var filteredArticles: [Article] {
        let key = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        return articles.filter { article in
            let matchKeyword = key.isEmpty || (article.title ?? "").contains(key) || (article.summary ?? "").contains(key)
            let matchCategory = categoryId.isEmpty || article.categoryId == categoryId
            return matchKeyword && matchCategory
        }
    }

    private func load() async {
        loading = true
        errorText = ""
        do {
            async let list = env.repository.articles()
            async let cats = env.repository.articleCategories()
            articles = try await list
            categories = try await cats
        } catch {
            errorText = (error as? ApiError)?.errorDescription ?? "加载失败"
        }
        loading = false
    }

    private func formatTime(_ value: String) -> String {
        value.replacingOccurrences(of: "T", with: " ").prefix(16).description
    }
}

struct ArticleDetailView: View {
    @EnvironmentObject var env: AppEnvironment
    let articleId: String

    var body: some View {
        RemoteContent(loader: { try await env.repository.article(articleId) }) { article in
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text(article.title ?? "")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(Tokens.textPrimary)
                    HStack(spacing: 10) {
                        if let author = article.author, !author.isEmpty {
                            Text(author)
                        }
                        if let publishAt = article.publishAt ?? article.createdAt {
                            Text(formatTime(publishAt))
                        }
                        if let views = article.viewCount {
                            Text("浏览 \(views)")
                        }
                    }
                    .font(.system(size: 12))
                    .foregroundColor(Tokens.textSecondary)
                    if let cover = article.coverUrl, let url = URL(string: cover) {
                        AsyncImage(url: url) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            Tokens.surfaceAlt
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 180)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    SectionCard {
                        RichText(content: article.content?.isEmpty == false ? article.content : (article.summary ?? "暂无内容"), fontSize: 15)
                    }
                }
                .padding(16)
            }
        }
        .pageBackground()
        .navigationTitle("文章详情")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func formatTime(_ value: String) -> String {
        value.replacingOccurrences(of: "T", with: " ").prefix(16).description
    }
}

struct TeacherView: View {
    @EnvironmentObject var env: AppEnvironment

    var body: some View {
        RemoteContent(loader: { try await env.repository.showcaseTeachers() }, emptyCheck: { $0.isEmpty }, emptyText: "暂无教师信息") { list in
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(list) { teacher in
                        SectionCard {
                            HStack(alignment: .top, spacing: 14) {
                                if let avatar = teacher.avatarUrl, let url = URL(string: avatar) {
                                    AsyncImage(url: url) { image in
                                        image.resizable().scaledToFill()
                                    } placeholder: {
                                        Tokens.primarySoft
                                    }
                                    .frame(width: 60, height: 60)
                                    .clipShape(Circle())
                                } else {
                                    Text(String((teacher.name ?? "?").prefix(1)))
                                        .font(.system(size: 22, weight: .bold))
                                        .foregroundColor(.white)
                                        .frame(width: 60, height: 60)
                                        .background(Tokens.primary)
                                        .clipShape(Circle())
                                }
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(teacher.name ?? "")
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundColor(Tokens.textPrimary)
                                    if let title = teacher.title, !title.isEmpty {
                                        Text(title)
                                            .font(.system(size: 12))
                                            .foregroundColor(Tokens.primary)
                                    }
                                    if let subject = teacher.subject, !subject.isEmpty {
                                        Text("学科：\(subject)")
                                            .font(.system(size: 12))
                                            .foregroundColor(Tokens.textSecondary)
                                    }
                                    if let org = teacher.orgName, !org.isEmpty {
                                        Text(org)
                                            .font(.system(size: 12))
                                            .foregroundColor(Tokens.textSecondary)
                                    }
                                    if let intro = teacher.intro, !intro.isEmpty {
                                        Text(intro)
                                            .font(.system(size: 12))
                                            .foregroundColor(Tokens.textSecondary)
                                            .lineSpacing(3)
                                            .lineLimit(4)
                                    }
                                }
                                Spacer(minLength: 0)
                            }
                        }
                    }
                }
                .padding(16)
            }
        }
        .pageBackground()
        .navigationTitle("教师风采")
        .navigationBarTitleDisplayMode(.inline)
    }
}
