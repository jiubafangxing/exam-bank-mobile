import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { repo } from '../common/repo/CandidateRepository';
import { AttemptReview, ReviewQuestion, ExamOption, ExamRouteParams, InteractionItem } from '../common/model/Models';
import { Tokens } from '../common/theme/Tokens';
import { Formatters } from '../common/util/Formatters';
import {
  CardContainer, TagPill, LoadingView, ErrorBanner, KeyValueRow, DividerLine, GradientHero
} from '../components/Common';
import { RichContent, htmlToText } from '../components/RichContent';
import { QuestionUtil } from '../common/util/QuestionUtil';
import { AppealDialog } from '../components/AppealDialog';

@Entry
@Component
struct ReviewPage {
  @State review: AttemptReview = {};
  @State loading: boolean = true;
  @State error: string = '';
  @State showAppeal: boolean = false;
  @State appealPaperId: string = '';
  @State appealQuestionId: string = '';
  @State appealLabel: string = '';

  aboutToAppear(): void {
    this.load();
  }

  async load(): Promise<void> {
    const params = router.getParams() as ExamRouteParams;
    try {
      this.review = await repo.review(params && params.attemptId ? params.attemptId : '');
      this.error = '';
    } catch (e) {
      this.error = (e as Error).message;
    } finally {
      this.loading = false;
    }
  }

  private policyText(policy?: string): string {
    switch (policy) {
      case 'NEVER': return '本场考试不展示答题详情';
      case 'AFTER_PUBLISH': return '成绩发布后可查看答题详情';
      case 'AFTER_END': return '考试结束后可查看答题详情';
      default: return '暂不可查看答题详情';
    }
  }

  private typeOf(item: ReviewQuestion): string {
    if (item.interactionType && item.interactionType.length > 0) return item.interactionType;
    return item.typeCode ? item.typeCode : '';
  }

  private formatAnswer(item: ReviewQuestion): string {
    const formatted = QuestionUtil.formatInteractionAnswer(item.interaction, item.myAnswerJson);
    return formatted.length > 0 ? formatted : '未作答';
  }

  private interactionItems(item: ReviewQuestion): InteractionItem[] {
    return QuestionUtil.interactionItems(item.interaction);
  }

  private showGroupMaterial(index: number): boolean {
    const list = this.review.questions ? this.review.questions : [];
    if (index < 0 || index >= list.length) return false;
    const item = list[index];
    if (!item.group || !item.group.material) return false;
    if (index === 0) return true;
    const prev = list[index - 1];
    return !prev.group || prev.group.groupNo !== item.group.groupNo;
  }

  private expectedText(item: ReviewQuestion): string {
    const expected = item.expected ? item.expected : [];
    const parts: string[] = [];
    for (let i = 0; i < expected.length; i++) {
      const formatted = QuestionUtil.formatInteractionAnswer(item.interaction, JSON.stringify([expected[i]]));
      parts.push(formatted.length > 0 ? formatted : expected[i]);
    }
    return parts.join(' / ');
  }

  private openAppeal(item: ReviewQuestion, index: number): void {
    this.appealPaperId = item.paperQuestionId ? item.paperQuestionId : '';
    this.appealQuestionId = item.questionId ? item.questionId : '';
    this.appealLabel = '第 ' + String(index + 1) + ' 题';
    this.showAppeal = true;
  }

  build() {
    Stack() {
      Column() {
      Row({ space: 10 }) {
        Text('返回')
          .fontSize(12).fontColor(Tokens.PRIMARY)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .backgroundColor(Tokens.PRIMARY_SOFT).borderRadius(14)
          .onClick(() => { router.back(); })
        Text('答题详情').fontSize(18).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
      }.width('100%').padding({ left: 14, right: 14, top: 10, bottom: 10 }).backgroundColor(Tokens.SURFACE)

      if (this.loading) {
        LoadingView()
      } else if (this.error.length > 0) {
        Column() { ErrorBanner({ message: this.error }) }.margin(16)
      } else if (this.review.allowed === false) {
        Column() { ErrorBanner({ message: this.policyText(this.review.policy) }) }.margin(16)
      } else {
        Scroll() {
          Column({ space: 12 }) {
            GradientHero({ gradientStart: Tokens.PRIMARY, gradientEnd: Tokens.HERO_END }) {
              Column({ space: 5 }) {
                Text('答题详情').fontSize(21).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
                Text('共 ' + String(this.review.questions ? this.review.questions.length : 0) + ' 题 · 得分 ' +
                  Formatters.scoreText(this.review.score ? this.review.score.totalScore : undefined))
                  .fontSize(13).fontColor('#E0FFFFFF')
              }.alignItems(HorizontalAlign.Start).width('100%')
            }

            CardContainer() {
              Row() {
                Text('共 ' + String(this.review.questions ? this.review.questions.length : 0) + ' 题')
                  .fontSize(13).fontColor(Tokens.TEXT_SECONDARY)
                Blank()
                Text('得分 ' + Formatters.scoreText(this.review.score ? this.review.score.totalScore : undefined))
                  .fontSize(15).fontWeight(FontWeight.Bold).fontColor(Tokens.PRIMARY)
              }.width('100%')
            }

            ForEach(this.review.questions ? this.review.questions : [], (item: ReviewQuestion, index: number) => {
              CardContainer() {
                Column({ space: 8 }) {
                  Row({ space: 8 }) {
                    Text('第 ' + (index + 1) + ' 题').fontSize(15).fontWeight(FontWeight.Bold)
                    TagPill({ label: QuestionUtil.typeText(this.typeOf(item)), fg: Tokens.PRIMARY, bg: Tokens.PRIMARY_SOFT })
                    if (item.correct === true) {
                      TagPill({ label: '正确', fg: Tokens.SUCCESS, bg: Tokens.SUCCESS_SOFT })
                    } else if (item.correct === false) {
                      TagPill({ label: '错误', fg: Tokens.DANGER, bg: Tokens.DANGER_SOFT })
                    } else {
                      TagPill({ label: '待阅卷', fg: Tokens.WARNING, bg: Tokens.WARNING_SOFT })
                    }
                    Blank()
                    Text(Formatters.scoreText(item.score) + ' 分').fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
                    Text('对该题申诉')
                      .fontSize(11).fontColor(Tokens.WARNING)
                      .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                      .backgroundColor(Tokens.WARNING_SOFT).borderRadius(12)
                      .onClick(() => { this.openAppeal(item, index); })
                  }.width('100%')

                  if (this.showGroupMaterial(index)) {
                    Column({ space: 5 }) {
                      if (item.group && item.group.title && item.group.title.length > 0) {
                        Text(item.group.title).fontSize(13).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
                      }
                      RichContent({ content: item.group && item.group.material ? item.group.material : '', fontSize: 14 })
                    }
                    .alignItems(HorizontalAlign.Start)
                    .width('100%').padding(12)
                    .backgroundColor(Tokens.SURFACE_ALT)
                    .borderRadius(10)
                  }

                  RichContent({ content: item.stem ? item.stem : '', fontSize: 15 })

                  if (item.options && item.options.length > 0) {
                    Column({ space: 3 }) {
                      ForEach(item.options, (option: ExamOption) => {
                        Row({ space: 8 }) {
                          Text(option.key ? option.key : '').fontSize(14).fontWeight(FontWeight.Bold).fontColor(Tokens.PRIMARY)
                          Text(htmlToText(option.text ? option.text : option.content)).fontSize(14).layoutWeight(1)
                        }.width('100%')
                      }, (option: ExamOption, i: number) => i.toString())
                    }.width('100%')
                  }

                  if (item.interaction && item.interaction.imageUrl && item.interaction.imageUrl.length > 0) {
                    Image(item.interaction.imageUrl).width('100%').height(200).borderRadius(10).objectFit(ImageFit.Contain)
                  } else if (this.interactionItems(item).length > 0) {
                    Column({ space: 4 }) {
                      ForEach(this.interactionItems(item), (entry: InteractionItem, i: number) => {
                        Row({ space: 8 }) {
                          Text(entry.key).fontSize(12).fontWeight(FontWeight.Bold).fontColor(Tokens.PRIMARY)
                          Text(htmlToText(entry.content)).fontSize(14).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
                        }.width('100%')
                      }, (entry: InteractionItem, i: number) => i.toString())
                    }.width('100%')
                  }

                  DividerLine()
                  KeyValueRow({ label: '我的答案', value: this.formatAnswer(item) })
                  if (item.expected && item.expected.length > 0) {
                    KeyValueRow({ label: '正确答案', value: this.expectedText(item) })
                  }
                  if (item.analysis) {
                    Column({ space: 4 }) {
                      Text('解析').fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
                      RichContent({ content: item.analysis, fontSize: 13 })
                    }
                    .width('100%')
                    .padding(10)
                    .backgroundColor(Tokens.SURFACE_ALT)
                    .borderRadius(8)
                    .alignItems(HorizontalAlign.Start)
                  }
                }.alignItems(HorizontalAlign.Start).width('100%')
              }
            }, (item: ReviewQuestion, index: number) => index.toString())
          }.padding(16)
        }.layoutWeight(1)
      }
      }
      .width('100%').height('100%').backgroundColor(Tokens.BACKGROUND)

      if (this.showAppeal) {
        AppealDialog({
          examId: this.review.examId ? this.review.examId : '',
          attemptId: this.review.attemptId ? this.review.attemptId : '',
          paperQuestionId: this.appealPaperId,
          questionId: this.appealQuestionId,
          questionLabel: this.appealLabel,
          titleText: '成绩申诉（单题）',
          onSubmitted: () => { promptAction.showToast({ message: '申诉已提交，请等待处理' }); },
          onClose: () => { this.showAppeal = false; }
        })
      }
    }
    .width('100%').height('100%')
  }
}
