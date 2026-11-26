import promptAction from '@ohos.promptAction';
import { repo } from '../common/repo/CandidateRepository';
import { AppealRequest } from '../common/model/Models';
import { Tokens } from '../common/theme/Tokens';

@Component
export struct AppealDialog {
  @Prop examId: string = '';
  @Prop attemptId: string = '';
  @Prop paperQuestionId: string = '';
  @Prop questionId: string = '';
  @Prop questionLabel: string = '';
  @Prop titleText: string = '成绩申诉';
  onSubmitted: () => void = () => {};
  onClose: () => void = () => {};
  @State reason: string = '';
  @State expectedScore: string = '';
  @State submitting: boolean = false;

  private close(): void {
    this.onClose();
  }

  private async submit(): Promise<void> {
    if (this.reason.trim().length === 0) {
      promptAction.showToast({ message: '请填写申诉理由' });
      return;
    }
    this.submitting = true;
    try {
      const body: AppealRequest = { reason: this.reason.trim() };
      if (this.expectedScore.length > 0) body.expectedScore = this.expectedScore;
      if (this.attemptId.length > 0) body.attemptId = this.attemptId;
      if (this.paperQuestionId.length > 0) body.paperQuestionId = this.paperQuestionId;
      if (this.examId.length > 0) body.examId = this.examId;
      if (this.questionId.length > 0) body.questionId = this.questionId;
      await repo.submitAppeal(body);
      promptAction.showToast({ message: '申诉已提交' });
      this.close();
      this.onSubmitted();
    } catch (e) {
      promptAction.showToast({ message: (e as Error).message });
    } finally {
      this.submitting = false;
    }
  }

  build() {
    Column() {
        Blank().onClick(() => { this.close(); })
        Column({ space: 12 }) {
          Text(this.titleText).fontSize(17).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
          Text(this.questionLabel.length > 0
            ? '申诉题目：' + this.questionLabel + '。提交后由考务老师复核。'
            : '提交后由考务老师复核，处理结果会通过站内消息通知你。')
            .fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
          TextArea({ text: this.reason, placeholder: '请说明你认为评分有误的具体原因' })
            .width('100%').height(110).fontSize(14)
            .backgroundColor(Tokens.SURFACE_ALT).borderRadius(8)
            .onChange((value: string) => {
              this.reason = value.length > 500 ? value.substring(0, 500) : value;
            })
          Text(String(this.reason.length) + '/500').fontSize(11).fontColor(Tokens.TEXT_TERTIARY)
          TextInput({ text: this.expectedScore, placeholder: '期望分数（可不填）' })
            .width('100%').height(44).fontSize(14)
            .backgroundColor(Tokens.SURFACE_ALT).borderRadius(8)
            .onChange((value: string) => { this.expectedScore = value; })
          Row({ space: 10 }) {
            Button('取消')
              .layoutWeight(1).height(44).borderRadius(Tokens.RADIUS_PILL)
              .backgroundColor(Tokens.SURFACE_ALT).fontColor(Tokens.TEXT_SECONDARY)
              .onClick(() => { this.close(); })
            Button(this.submitting ? '提交中…' : '提交申诉')
              .layoutWeight(1).height(44).borderRadius(Tokens.RADIUS_PILL)
              .backgroundColor(Tokens.PRIMARY).fontColor('#FFFFFF')
              .enabled(!this.submitting)
              .onClick(() => { this.submit(); })
          }.width('100%').margin({ top: 6 })
        }
        .width('100%').padding(20).backgroundColor(Tokens.SURFACE)
        .borderRadius({ topLeft: 20, topRight: 20 })
    }
    .width('100%').height('100%').backgroundColor('#66000000').justifyContent(FlexAlign.End)
  }
}
