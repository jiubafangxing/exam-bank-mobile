import router from '@ohos.router';
import { repo } from '../common/repo/CandidateRepository';
import { Article, ExamRouteParams } from '../common/model/Models';
import { Tokens } from '../common/theme/Tokens';
import { CardContainer, LoadingView, ErrorBanner } from '../components/Common';
import { RichContent } from '../components/RichContent';

@Entry
@Component
struct ArticleDetailPage {
  @State article: Article = {};
  @State loading: boolean = true;
  @State error: string = '';

  aboutToAppear(): void {
    this.load();
  }

  async load(): Promise<void> {
    const params = router.getParams() as ExamRouteParams;
    try {
      this.article = await repo.article(params && params.articleId ? params.articleId : '');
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
        Text('文章详情').fontSize(18).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
      }.width('100%').padding({ left: 14, right: 14, top: 10, bottom: 10 }).backgroundColor(Tokens.SURFACE)
      if (this.loading) {
        LoadingView()
      } else if (this.error.length > 0) {
        Column() { ErrorBanner({ message: this.error }) }.margin(16)
      } else {
        Scroll() {
          Column({ space: 12 }) {
            Text(this.article.title ? this.article.title : '').fontSize(20).fontWeight(FontWeight.Bold).width('100%')
            Text((this.article.author ? this.article.author : '平台') + ' · '
              + this.formatTime(this.article.publishAt ? this.article.publishAt : this.article.createdAt)
              + ' · 浏览 ' + String(this.article.viewCount ? this.article.viewCount : 0))
              .fontSize(12).fontColor(Tokens.TEXT_SECONDARY).width('100%')
            if (this.article.coverUrl && this.article.coverUrl.length > 0) {
              Image(this.article.coverUrl).width('100%').height(180).borderRadius(14).objectFit(ImageFit.Cover)
            }
            CardContainer() {
              RichContent({ content: this.article.content ? this.article.content : (this.article.summary ? this.article.summary : '暂无内容'), fontSize: 15 })
            }
          }.padding(16)
        }.layoutWeight(1)
      }
    }
    .width('100%').height('100%').backgroundColor(Tokens.BACKGROUND)
  }
}
