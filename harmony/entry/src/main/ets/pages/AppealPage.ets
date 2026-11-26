import router from '@ohos.router';
import { repo } from '../common/repo/CandidateRepository';
import { AppealItem } from '../common/model/Models';
import { Tokens } from '../common/theme/Tokens';
import { CardContainer, TagPill, LoadingView, ErrorBanner, EmptyView, SmallAction } from '../components/Common';
import { RichContent } from '../components/RichContent';

@Entry
@Component
struct AppealPage {
  @State list: AppealItem[] = [];
  @State loading: boolean = true;
  @State error: string = '';

  aboutToAppear(): void {
    this.load();
  }

  async load(): Promise<void> {
    try {
      this.list = await repo.appeals();
      this.error = '';
    } catch (e) {
      this.error = (e as Error).message;
    } finally {
      this.loading = false;
    }
  }

  private statusText(status?: string): string {
    if (status === 'APPROVED') return '已通过';
    if (status === 'REJECTED') return '已驳回';
    return '待审核';
  }

  private statusFg(status?: string): string {
    if (status === 'APPROVED') return Tokens.SUCCESS;
    if (status === 'REJECTED') return Tokens.DANGER;
    return Tokens.WARNING;
  }

  private statusBg(status?: string): string {
    if (status === 'APPROVED') return Tokens.SUCCESS_SOFT;
    if (status === 'REJECTED') return Tokens.DANGER_SOFT;
    return Tokens.WARNING_SOFT;
  }

  private formatTime(value?: string): string {
    return value ? value.replace('T', ' ').substring(0, 16) : '';
  }

  build() {
    Column() {
      Row({ space: 10 }) {
        Text('返回')
          .fontSize(12).fontColor(Tokens.PRIMARY)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .backgroundColor(Tokens.PRIMARY_SOFT).borderRadius(14)
          .onClick(() => { router.back(); })
        Text('成绩申诉').fontSize(18).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
        SmallAction({ label: '去成绩页申诉', onTap: () => { router.pushUrl({ url: 'pages/ScorePage' }); } })
      }.width('100%').padding({ left: 14, right: 14, top: 10, bottom: 10 }).backgroundColor(Tokens.SURFACE)

      Row({ space: 8 }) {
        Text('说').fontSize(12).fontColor(Tokens.PRIMARY).width(24).height(24).textAlign(TextAlign.Center)
          .backgroundColor(Tokens.PRIMARY_SOFT).borderRadius(12)
        Text('如需申诉，请从“我的成绩”或“答题详情”中选择对应考试/题目发起，无需填写考试编号。')
          .fontSize(12).fontColor(Tokens.PRIMARY_DARK).layoutWeight(1)
      }
      .width('100%').padding(12).margin(12)
      .backgroundColor(Tokens.PRIMARY_SOFT).borderRadius(10)

      if (this.loading) {
        LoadingView()
      } else if (this.error.length > 0) {
        Column() { ErrorBanner({ message: this.error }) }.margin(16)
      } else if (this.list.length === 0) {
        EmptyView({ text: '暂无申诉记录，可从成绩页发起申诉' })
      } else {
        Scroll() {
          Column({ space: 10 }) {
            ForEach(this.list, (appeal: AppealItem, index: number) => {
              CardContainer() {
                Column({ space: 6 }) {
                  Row({ space: 8 }) {
                    Text(appeal.examName ? appeal.examName : '考试')
                      .fontSize(15).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
                    TagPill({
                      label: this.statusText(appeal.status),
                      fg: this.statusFg(appeal.status),
                      bg: this.statusBg(appeal.status)
                    })
                  }.width('100%')
                  Text(appeal.questionNo ? '第 ' + String(appeal.questionNo) + ' 题' : '整场考试')
                    .fontSize(13).fontColor(Tokens.PRIMARY)
                  if (appeal.questionStem && appeal.questionStem.length > 0) {
                    RichContent({ content: appeal.questionStem ? appeal.questionStem : '', fontSize: 13 })
                  }
                  Text(appeal.reason ? appeal.reason : '')
                    .fontSize(14).fontColor(Tokens.TEXT_PRIMARY)
                  if (appeal.reply && appeal.reply.length > 0) {
                    Row({ space: 8 }) {
                      TagPill({ label: '回复', fg: Tokens.PRIMARY, bg: Tokens.PRIMARY_SOFT })
                      Text(appeal.reply).fontSize(13).fontColor(Tokens.PRIMARY_DARK).layoutWeight(1)
                    }.width('100%').padding(10).backgroundColor(Tokens.PRIMARY_SOFT).borderRadius(8)
                  }
                  Text(this.formatTime(appeal.createdAt)).fontSize(11).fontColor(Tokens.TEXT_TERTIARY)
                }.alignItems(HorizontalAlign.Start).width('100%')
              }
            }, (appeal: AppealItem, index: number) => index.toString())
            Row().height(16)
          }.padding(12)
        }.layoutWeight(1)
      }
    }
    .width('100%').height('100%').backgroundColor(Tokens.BACKGROUND)
  }
}
