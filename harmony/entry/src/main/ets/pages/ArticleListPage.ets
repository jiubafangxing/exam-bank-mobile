import router from '@ohos.router';
import { repo } from '../common/repo/CandidateRepository';
import { Article, ArticleCategory } from '../common/model/Models';
import { Tokens } from '../common/theme/Tokens';
import { CardContainer, LoadingView, ErrorBanner, TagPill, EmptyView } from '../components/Common';

@Entry
@Component
struct ArticleListPage {
  @State list: Article[] = [];
  @State loading: boolean = true;
  @State error: string = '';
  @State keyword: string = '';
  @State categoryId: string = '';
  @State categories: ArticleCategory[] = [];

  aboutToAppear(): void {
    this.loadCategories();
    this.load();
  }

  async loadCategories(): Promise<void> {
    try {
      this.categories = await repo.articleCategories();
    } catch (e) {
      this.categories = [];
    }
  }

  async load(): Promise<void> {
    try {
      const params = new Map<string, string>();
      if (this.categoryId.length > 0) params.set('categoryId', this.categoryId);
      if (this.keyword.length > 0) params.set('keyword', this.keyword);
      params.set('limit', '50');
      this.list = await repo.articles(params);
      this.error = '';
    } catch (e) {
      this.error = (e as Error).message;
    } finally {
      this.loading = false;
    }
  }

  private formatTime(value?: string): string {
    if (!value) return '-';
    return value.replace('T', ' ').substring(0, 16);
  }

  build() {
    Column() {
      Row({ space: 10 }) {
        Text('返回')
          .fontSize(12).fontColor(Tokens.PRIMARY)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .backgroundColor(Tokens.PRIMARY_SOFT).borderRadius(14)
          .onClick(() => { router.back(); })
        Text('文章中心').fontSize(18).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
      }.width('100%').padding({ left: 14, right: 14, top: 10, bottom: 10 }).backgroundColor(Tokens.SURFACE)

      Row({ space: 8 }) {
        TextInput({ placeholder: '搜索文章', text: this.keyword })
          .layoutWeight(1).height(42).backgroundColor(Tokens.SURFACE).borderRadius(10)
          .onChange((v: string) => { this.keyword = v; })
          .onSubmit(() => { this.load(); })
        Button('搜索').height(42).fontSize(13).backgroundColor(Tokens.PRIMARY)
          .onClick(() => { this.load(); })
      }.width('100%').padding({ left: 16, right: 16 })

      Scroll() {
        Row({ space: 8 }) {
          Column() {
            TagPill({ label: '全部', fg: this.categoryId.length === 0 ? '#FFFFFF' : Tokens.TEXT_SECONDARY,
              bg: this.categoryId.length === 0 ? Tokens.PRIMARY : Tokens.SURFACE_ALT })
          }.onClick(() => { this.categoryId = ''; this.load(); })
          ForEach(this.categories, (category: ArticleCategory, index: number) => {
            Column() {
              TagPill({
                label: category.name ? category.name : '',
                fg: this.categoryId === category.id ? '#FFFFFF' : Tokens.TEXT_SECONDARY,
                bg: this.categoryId === category.id ? Tokens.PRIMARY : Tokens.SURFACE_ALT
              })
            }.onClick(() => { this.categoryId = category.id ? category.id : ''; this.load(); })
          }, (category: ArticleCategory, index: number) => index.toString())
        }.padding({ left: 16, right: 16, top: 8, bottom: 8 })
      }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).width('100%')

      if (this.loading) {
        LoadingView()
      } else if (this.error.length > 0) {
        Column() { ErrorBanner({ message: this.error }) }.margin(16)
      } else if (this.list.length === 0) {
        EmptyView({ text: '暂无文章' })
      } else {
        Scroll() {
          Column({ space: 8 }) {
            ForEach(this.list, (article: Article) => {
              Column() {
                CardContainer() {
                  Row({ space: 12 }) {
                    if (article.coverUrl) {
                      Image(article.coverUrl).width(64).height(64).borderRadius(10).objectFit(ImageFit.Cover)
                    }
                    Column({ space: 4 }) {
                      Text(article.title ? article.title : '').fontSize(15).fontWeight(FontWeight.Medium).maxLines(2)
                      if (article.summary) {
                        Text(article.summary).fontSize(12).fontColor(Tokens.TEXT_SECONDARY).maxLines(2)
                      }
                      Text(this.formatTime(article.publishAt ? article.publishAt : article.createdAt)
                        + ' · 浏览 ' + String(article.viewCount ? article.viewCount : 0))
                        .fontSize(11).fontColor(Tokens.TEXT_TERTIARY)
                    }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                  }.width('100%')
                }
              }
              .onClick(() => {
                router.pushUrl({ url: 'pages/ArticleDetailPage', params: { articleId: article.id } });
              })
            }, (article: Article, index: number) => index.toString())
          }.padding(16)
        }.layoutWeight(1)
      }
    }
    .width('100%').height('100%').backgroundColor(Tokens.BACKGROUND)
  }
}
