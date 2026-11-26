import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { repo } from '../common/repo/CandidateRepository';
import { SubmitResult, ExamRouteParams } from '../common/model/Models';
import { Tokens } from '../common/theme/Tokens';
import { Formatters } from '../common/util/Formatters';
import {
  CardContainer, TagPill, LoadingView, ErrorBanner, KeyValueRow, DividerLine,
  PrimaryButton, SecondaryButton
} from '../components/Common';
import { AppealDialog } from '../components/AppealDialog';

@Entry
@Component
struct ResultPage {
  @State result: SubmitResult = {};
  @State loading: boolean = true;
  @State error: string = '';
  @State showAppeal: boolean = false;

  aboutToAppear(): void {
    this.load();
  }

  async load(): Promise<void> {
    const params = router.getParams() as ExamRouteParams;
    try {
      this.result = await repo.result(params && params.attemptId ? params.attemptId : '');
      this.error = '';
    } catch (e) {
      this.error = (e as Error).message;
    } finally {
      this.loading = false;
    }
  }

  private totalScore(): number {
    const total = (this.result.objectiveTotal ? this.result.objectiveTotal : 0)
      + (this.result.subjectiveTotal ? this.result.subjectiveTotal : 0);
    return total > 0 ? total : 0;
  }

  private fraction(): number {
    const total = this.totalScore();
    if (total <= 0) return 0;
    const score = this.result.totalScore ? this.result.totalScore : 0;
    const ratio = score / total;
    if (ratio < 0) return 0;
    if (ratio > 1) return 1;
    return ratio;
  }

  build() {
    Stack() {
      Column() {
      Row({ space: 10 }) {
        Text('返回')
          .fontSize(12).fontColor(Tokens.PRIMARY)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .backgroundColor(Tokens.PRIMARY_SOFT).borderRadius(14)
          .onClick(() => { router.replaceUrl({ url: 'pages/Index' }); })
        Text('考试成绩').fontSize(18).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
      }.width('100%').padding({ left: 14, right: 14, top: 10, bottom: 10 }).backgroundColor(Tokens.SURFACE)

      if (this.loading) {
        LoadingView()
      } else if (this.error.length > 0) {
        Column() { ErrorBanner({ message: this.error }) }.margin(16)
      } else {
        Scroll() {
          Column({ space: 16 }) {
            CardContainer() {
              Column() {
                Stack({ alignContent: Alignment.Center }) {
                  Progress({
                    value: this.fraction() * 100,
                    total: 100,
                    type: ProgressType.Ring
                  })
                    .width(150).height(150)
                    .color(Tokens.PRIMARY)
                    .backgroundColor(Tokens.PRIMARY_SOFT)
                    .style({ strokeWidth: 11 })
                  Column({ space: 2 }) {
                    Text(Formatters.scoreText(this.result.totalScore))
                      .fontSize(44).fontWeight(FontWeight.Bold).fontColor(Tokens.PRIMARY_DEEP)
                    Text('总分').fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
                  }
                }
                .width(150).height(150)
                .margin({ top: 6 })

                if (this.result.isPassed === true) {
                  TagPill({ label: '考试通过', fg: Tokens.SUCCESS, bg: Tokens.SUCCESS_SOFT })
                    .margin({ top: 12 })
                } else if (this.result.isPassed === false) {
                  TagPill({ label: '未通过', fg: Tokens.DANGER, bg: Tokens.DANGER_SOFT })
                    .margin({ top: 12 })
                } else {
                  TagPill({ label: '主观题阅卷中', fg: Tokens.WARNING, bg: Tokens.WARNING_SOFT })
                    .margin({ top: 12 })
                }
                Text('满分 ' + Formatters.scoreText(this.totalScore()))
                  .fontSize(12).fontColor(Tokens.TEXT_TERTIARY).margin({ top: 6 })

                DividerLine().margin({ top: 14, bottom: 10 })
                KeyValueRow({ label: '客观题', value: Formatters.scoreText(this.result.objectiveScore) + ' / ' + Formatters.scoreText(this.result.objectiveTotal) })
                KeyValueRow({ label: '主观题', value: Formatters.scoreText(this.result.subjectiveScore) + ' / ' + Formatters.scoreText(this.result.subjectiveTotal) })
                KeyValueRow({ label: '答对', value: String(this.result.correctCount ? this.result.correctCount : 0) + ' 题' })
                KeyValueRow({ label: '答错', value: String(this.result.wrongCount ? this.result.wrongCount : 0) + ' 题' })
                KeyValueRow({ label: '待阅', value: String(this.result.pendingCount ? this.result.pendingCount : 0) + ' 题' })
                KeyValueRow({ label: '交卷方式', value: this.result.auto === true ? '超时自动交卷' : '手动交卷' })
                if (this.result.submittedAt && this.result.submittedAt.length > 0) {
                  KeyValueRow({ label: '交卷时间', value: this.result.submittedAt })
                }
              }.width('100%')
            }

            PrimaryButton({
              label: '查看答题详情',
              onTap: () => {
                router.pushUrl({ url: 'pages/ReviewPage', params: { attemptId: this.result.attemptId } });
              }
            })
            Button('成绩申诉')
              .width('100%').height(46).borderRadius(Tokens.RADIUS_PILL)
              .backgroundColor(Tokens.WARNING_SOFT).fontColor(Tokens.WARNING)
              .onClick(() => { this.showAppeal = true; })
            SecondaryButton({
              label: '返回首页',
              onTap: () => { router.replaceUrl({ url: 'pages/Index' }); }
            })
            Text('成绩以学校最终发布为准；如有疑问请联系考务老师。')
              .fontSize(12).fontColor(Tokens.TEXT_SECONDARY).textAlign(TextAlign.Center)
          }.padding(16)
        }.layoutWeight(1)
      }
      }
      .width('100%').height('100%').backgroundColor(Tokens.BACKGROUND)

      if (this.showAppeal) {
        AppealDialog({
          examId: this.result.examId ? this.result.examId : '',
          attemptId: this.result.attemptId ? this.result.attemptId : '',
          titleText: '成绩申诉（整场考试）',
          onSubmitted: () => { promptAction.showToast({ message: '申诉已提交，请等待处理' }); },
          onClose: () => { this.showAppeal = false; }
        })
      }
    }
    .width('100%').height('100%')
  }
}
