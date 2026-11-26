import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { repo } from '../common/repo/CandidateRepository';
import {
  ExamOption, ExamRouteParams, PracticeAnswerRequest, PracticeRecord,
  PracticeVerdict, Question
} from '../common/model/Models';
import { Tokens } from '../common/theme/Tokens';
import { Formatters } from '../common/util/Formatters';
import { QuestionUtil } from '../common/util/QuestionUtil';
import { CardContainer, TagPill, LoadingView, ErrorBanner, PrimaryButton, SecondaryButton } from '../components/Common';
import { RichContent, htmlToText } from '../components/RichContent';
import { QuestionInteraction } from '../components/QuestionInteraction';

@Entry
@Component
struct PracticeTakingPage {
  @State record: PracticeRecord = {};
  @State questions: Question[] = [];
  @State index: number = 0;
  @State selected: string[] = [];
  @State fillInputs: string[] = [];
  @State essayText: string = '';
  @State interactionJson: string = '';
  @State interactionText: string = '';
  @State savedAnswers: string[] = [];
  @State answeredCount: number = 0;
  @State correctCount: number = 0;
  @State wrongCount: number = 0;
  @State hasVerdict: boolean = false;
  @State verdictValue: number = -1;
  @State expectedText: string = '';
  @State expectedKeys: string[] = [];
  @State verdictAnalysis: string = '';
  @State submitting: boolean = false;
  @State loading: boolean = true;
  @State error: string = '';
  @State showDone: boolean = false;

  aboutToAppear(): void {
    this.load();
  }

  async load(): Promise<void> {
    this.loading = true;
    const params = router.getParams() as ExamRouteParams;
    const recordId = params && params.recordId ? params.recordId : '';
    const setId = params && params.setId ? params.setId : '';
    try {
      const data: PracticeRecord = recordId.length > 0
        ? await repo.practiceState(recordId) : await repo.practiceStart(setId);
      this.record = data;
      const list = data.questions ? data.questions : [];
      this.questions = list.length > 0 ? list : (data.question ? [data.question] : []);
      const saved: string[] = [];
      for (let i = 0; i < this.questions.length; i++) saved.push('');
      const answers = data.answers ? data.answers : [];
      for (let i = 0; i < answers.length; i++) {
        const answer = answers[i];
        const target = this.indexOfQuestion(answer.questionId ? answer.questionId : '');
        if (target >= 0) saved[target] = answer.answerJson ? answer.answerJson : (answer.answerText ? answer.answerText : '');
      }
      this.savedAnswers = saved;
      this.answeredCount = data.answeredCount ? data.answeredCount : this.countAnswered();
      this.correctCount = data.correctCount ? data.correctCount : 0;
      this.wrongCount = data.wrongCount ? data.wrongCount : 0;
      const start = data.currentIndex ? data.currentIndex : this.firstUnanswered();
      this.index = start >= 0 && start < this.questions.length ? start : 0;
      this.resetCurrent();
      this.error = '';
    } catch (e) {
      this.error = (e as Error).message;
    } finally {
      this.loading = false;
    }
  }

  private indexOfQuestion(questionId: string): number {
    for (let i = 0; i < this.questions.length; i++) {
      if (this.questions[i].questionId === questionId) return i;
    }
    return -1;
  }

  private firstUnanswered(): number {
    for (let i = 0; i < this.savedAnswers.length; i++) {
      if (!this.savedAnswers[i] || this.savedAnswers[i].length === 0) return i;
    }
    return 0;
  }

  private countAnswered(): number {
    let count = 0;
    for (let i = 0; i < this.savedAnswers.length; i++) {
      if (this.savedAnswers[i] && this.savedAnswers[i].length > 0) count++;
    }
    return count;
  }

  private resolvedType(question: Question): string {
    return QuestionUtil.resolvedType(question);
  }

  private blankCount(question: Question): number {
    const blanks = question.blanks ? question.blanks : 0;
    return blanks > 0 ? blanks : 1;
  }

  private parseArray(raw: string): string[] {
    const result: string[] = [];
    if (!raw || raw.length === 0) return result;
    try {
      const parsed = JSON.parse(raw) as Object;
      if (Array.isArray(parsed)) {
        const list = parsed as Object[];
        for (let i = 0; i < list.length; i++) result.push(String(list[i]));
      }
    } catch (e) {
      return result;
    }
    return result;
  }

  private resetCurrent(): void {
    this.selected = [];
    this.essayText = '';
    this.fillInputs = [];
    this.interactionJson = '';
    this.interactionText = '';
    this.hasVerdict = false;
    this.verdictValue = -1;
    this.expectedText = '';
    this.expectedKeys = [];
    this.verdictAnalysis = '';
    if (this.questions.length <= this.index) return;
    const question = this.questions[this.index];
    const saved = this.savedAnswers[this.index] ? this.savedAnswers[this.index] : '';
    const type = this.resolvedType(question).toUpperCase();
    if (QuestionUtil.isChoice(type)) {
      const parsed = this.parseArray(saved);
      this.selected = parsed.length > 0 ? parsed : (saved.length > 0 ? [saved] : []);
    } else if (QuestionUtil.isAdvanced(type)) {
      this.interactionJson = saved;
    } else if (QuestionUtil.isEssay(type)) {
      this.essayText = saved;
    } else {
      const parsed = this.parseArray(saved);
      const count = this.blankCount(question);
      const values: string[] = [];
      for (let i = 0; i < count; i++) values.push(i < parsed.length ? parsed[i] : '');
      this.fillInputs = values;
    }
  }

  private choose(key: string): void {
    if (this.hasVerdict) return;
    const type = this.resolvedType(this.questions[this.index]).toUpperCase();
    const next = this.selected.slice();
    if (type === 'MULTIPLE') {
      const pos = next.indexOf(key);
      if (pos >= 0) next.splice(pos, 1); else next.push(key);
    } else {
      next.splice(0, next.length, key);
    }
    this.selected = next;
  }

  private updateFill(blank: number, value: string): void {
    const next = this.fillInputs.slice();
    while (next.length <= blank) next.push('');
    next[blank] = value;
    this.fillInputs = next;
  }

  private hasAnyAnswer(): boolean {
    if (this.selected.length > 0) return true;
    if (this.interactionJson.length > 0 || this.interactionText.length > 0) return true;
    for (let i = 0; i < this.fillInputs.length; i++) {
      if (this.fillInputs[i].length > 0) return true;
    }
    return this.essayText.length > 0;
  }

  private answerPayload(): string {
    if (this.questions.length <= this.index) return '';
    const question = this.questions[this.index];
    const type = this.resolvedType(question).toUpperCase();
    if (QuestionUtil.isChoice(type)) {
      if (this.selected.length === 0) return '';
      return type === 'MULTIPLE' ? JSON.stringify(this.selected) : this.selected[0];
    }
    if (QuestionUtil.isAdvanced(type)) {
      return this.interactionJson.length > 0 ? this.interactionJson : this.interactionText;
    }
    if (QuestionUtil.isEssay(type)) return this.essayText.trim();
    if (type === 'FILL') {
      let hasValue = false;
      for (let i = 0; i < this.fillInputs.length; i++) {
        if (this.fillInputs[i].trim().length > 0) hasValue = true;
      }
      return hasValue ? JSON.stringify(this.fillInputs) : '';
    }
    return '';
  }

  private async submitCurrent(): Promise<void> {
    if (this.submitting || this.hasVerdict) return;
    if (this.questions.length <= this.index) return;
    const payload = this.answerPayload();
    if (payload.length === 0) {
      promptAction.showToast({ message: '请先作答本题' });
      return;
    }
    const question = this.questions[this.index];
    const body: PracticeAnswerRequest = {
      questionId: question.questionId ? question.questionId : (question.paperQuestionId ? question.paperQuestionId : ''),
      answerJson: payload,
      elapsedMs: 0
    };
    this.submitting = true;
    try {
      const v: PracticeVerdict = await repo.practiceAnswer(this.record.recordId ? this.record.recordId : '', body);
      const saved = this.savedAnswers.slice();
      saved[this.index] = payload;
      this.savedAnswers = saved;
      this.verdictValue = v.correct === undefined || v.correct === null ? -1 : (v.correct ? 1 : 0);
      this.expectedText = v.expectedText ? v.expectedText : (v.expected ? v.expected.join(' / ') : '');
      const keys: string[] = [];
      if (v.expectedKeys) {
        for (let i = 0; i < v.expectedKeys.length; i++) keys.push(v.expectedKeys[i].toUpperCase());
      }
      this.expectedKeys = keys;
      this.verdictAnalysis = v.analysis ? v.analysis : '';
      this.answeredCount = v.answeredCount !== undefined ? v.answeredCount : this.countAnswered();
      this.correctCount = v.correctCount !== undefined
        ? v.correctCount : this.correctCount + (v.correct === true ? 1 : 0);
      this.wrongCount = v.wrongCount !== undefined
        ? v.wrongCount : this.wrongCount + (v.correct === false ? 1 : 0);
      this.hasVerdict = true;
      if (this.answeredCount >= this.questions.length) {
        this.showDone = true;
      }
    } catch (e) {
      promptAction.showToast({ message: (e as Error).message });
    } finally {
      this.submitting = false;
    }
  }

  private goTo(target: number): void {
    if (target < 0 || target >= this.questions.length) return;
    this.index = target;
    this.resetCurrent();
  }

  private goNext(): void {
    if (this.index < this.questions.length - 1) {
      this.goTo(this.index + 1);
    } else {
      this.showDone = true;
    }
  }

  private confirmExit(): void {
    this.showDone = true;
  }

  private async finishAndExit(): Promise<void> {
    try {
      const result = await repo.practiceFinish(this.record.recordId ? this.record.recordId : '');
      const awarded = result.awardedPoints ? result.awardedPoints : 0;
      promptAction.showToast({ message: awarded > 0 ? '练习完成，获得 ' + String(awarded) + ' 积分' : '练习已完成，错题已收录' });
      router.replaceUrl({ url: 'pages/Index', params: { tab: 2 } });
    } catch (e) {
      promptAction.showToast({ message: (e as Error).message });
    }
  }

  private isCorrectKey(key: string): boolean {
    return this.hasVerdict && this.expectedKeys.indexOf(key.toUpperCase()) >= 0;
  }

  private isSelected(key: string): boolean {
    return this.selected.indexOf(key) >= 0;
  }

  private progressPercent(): number {
    const total = this.record.questionCount ? this.record.questionCount : this.questions.length;
    if (total <= 0) return 0;
    const percent = Math.round(this.answeredCount / total * 100);
    return percent > 100 ? 100 : percent;
  }

  private navDots(): number[] {
    const result: number[] = [];
    for (let i = 0; i < this.questions.length; i++) result.push(i);
    return result;
  }

  build() {
    Stack() {
      Column() {
        Row({ space: 10 }) {
          Text('返回')
            .fontSize(12).fontColor(Tokens.PRIMARY)
            .padding({ left: 12, right: 12, top: 6, bottom: 6 })
            .backgroundColor(Tokens.PRIMARY_SOFT).borderRadius(14)
            .onClick(() => { this.confirmExit(); })
          Text(this.record.title ? this.record.title : (this.record.setName ? this.record.setName : '在线练习'))
            .fontSize(16).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
            .layoutWeight(1).maxLines(1)
          Text('第 ' + String(this.index + 1) + ' / ' + String(this.questions.length) + ' 题')
            .fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
        }
        .width('100%').padding({ left: 14, right: 14, top: 10, bottom: 10 })
        .backgroundColor(Tokens.SURFACE)

        if (this.loading) {
          LoadingView()
        } else if (this.error.length > 0) {
          Column({ space: 12 }) {
            ErrorBanner({ message: this.error })
            SecondaryButton({ label: '重试', onTap: () => { this.load(); } })
          }.padding(16)
        } else if (this.questions.length > this.index) {
          Scroll() {
            Column({ space: 12 }) {
              CardContainer() {
                Column({ space: 8 }) {
                  Row() {
                    Text((this.record.title ? this.record.title : '练习') + ' · 第 '
                      + String(this.record.attemptNo ? this.record.attemptNo : 1) + ' 次')
                      .fontSize(14).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
                    Text('已答 ' + String(this.answeredCount) + '/' + String(this.record.questionCount ? this.record.questionCount : this.questions.length))
                      .fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
                  }.width('100%')
                  Stack({ alignContent: Alignment.Start }) {
                    Row().width('100%').height(6).backgroundColor(Tokens.BORDER).borderRadius(3)
                    Row().width(this.progressPercent() + '%').height(6).backgroundColor(Tokens.PRIMARY).borderRadius(3)
                  }.width('100%')
                  Row({ space: 14 }) {
                    Text('对 ' + String(this.correctCount)).fontSize(12).fontColor(Tokens.SUCCESS)
                    Text('错 ' + String(this.wrongCount)).fontSize(12).fontColor(Tokens.DANGER)
                    Text('共 ' + String(this.questions.length) + ' 题').fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
                  }.width('100%')
                }.alignItems(HorizontalAlign.Start).width('100%')
              }

              CardContainer() {
                Flex({ wrap: FlexWrap.Wrap }) {
                  ForEach(this.navDots(), (dot: number) => {
                    Text(String(dot + 1))
                      .width(34).height(34).textAlign(TextAlign.Center)
                      .fontSize(13)
                      .fontColor(dot === this.index ? Tokens.PRIMARY
                        : (this.savedAnswers[dot] && this.savedAnswers[dot].length > 0 ? Tokens.SUCCESS : Tokens.TEXT_SECONDARY))
                      .backgroundColor(dot === this.index ? Tokens.PRIMARY_SOFT
                        : (this.savedAnswers[dot] && this.savedAnswers[dot].length > 0 ? Tokens.SUCCESS_SOFT : Tokens.SURFACE))
                      .border({
                        width: 1,
                        color: dot === this.index ? Tokens.PRIMARY
                          : (this.savedAnswers[dot] && this.savedAnswers[dot].length > 0 ? Tokens.SUCCESS : Tokens.BORDER)
                      })
                      .borderRadius(8)
                      .margin({ right: 8, bottom: 8 })
                      .onClick(() => { this.goTo(dot); })
                  }, (dot: number) => dot.toString())
                }.width('100%')
              }

              this.questionCard()
              if (this.hasVerdict) this.verdictCard()
              Row().height(8)
            }.padding(16)
          }.layoutWeight(1)

          Column({ space: 8 }) {
            PrimaryButton({
              label: this.hasVerdict ? (this.index < this.questions.length - 1 ? '下一题' : '完成练习')
                : (this.submitting ? '提交中…' : '提交本题'),
              isEnabled: this.hasVerdict || (!this.submitting && this.hasAnyAnswer()),
              loading: this.submitting,
              onTap: () => {
                if (this.hasVerdict) this.goNext(); else this.submitCurrent();
              }
            })
            Row({ space: 8 }) {
              SecondaryButton({
                label: '上一题',
                isEnabled: this.index > 0,
                onTap: () => { this.goTo(this.index - 1); }
              })
              SecondaryButton({
                label: '下一题',
                isEnabled: this.index < this.questions.length - 1,
                onTap: () => { this.goTo(this.index + 1); }
              })
              SecondaryButton({
                label: '进入下一题',
                isEnabled: true,
                onTap: () => { this.goNext(); }
              })
            }.width('100%')
            Text('结束练习')
              .width('100%').height(44).textAlign(TextAlign.Center).fontSize(14)
              .fontColor(Tokens.TEXT_SECONDARY)
              .backgroundColor(Tokens.SURFACE).borderRadius(Tokens.RADIUS_LG)
              .onClick(() => { this.confirmExit(); })
          }
          .width('100%').padding(12).backgroundColor(Tokens.BACKGROUND)
        } else {
          Text('暂无题目').fontSize(14).fontColor(Tokens.TEXT_SECONDARY).padding(48)
        }
      }
      .width('100%').height('100%').backgroundColor(Tokens.BACKGROUND)

      if (this.showDone) {
        Column() {
          Blank()
          Column({ space: 10 }) {
            Text('练习进度').fontSize(17).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
            Text('已作答 ' + String(this.answeredCount) + '/' + String(this.record.questionCount ? this.record.questionCount : this.questions.length) + ' 题')
              .fontSize(14).fontColor(Tokens.TEXT_PRIMARY)
            Text('正确 ' + String(this.correctCount) + ' 题 · 错误 ' + String(this.wrongCount) + ' 题')
              .fontSize(13).fontColor(Tokens.TEXT_SECONDARY)
            Text('结束后错题会自动收录到错题集').fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
            Row({ space: 10 }) {
              Button('继续练习')
                .layoutWeight(1).height(44).backgroundColor(Tokens.SURFACE_ALT).fontColor(Tokens.TEXT_SECONDARY)
                .onClick(() => { this.showDone = false; })
              Button('结束并退出')
                .layoutWeight(1).height(44).backgroundColor(Tokens.PRIMARY).fontColor('#FFFFFF')
                .onClick(() => { this.showDone = false; this.finishAndExit(); })
            }.width('100%').margin({ top: 8 })
          }
          .width('100%').padding(20).backgroundColor(Tokens.SURFACE)
          .borderRadius({ topLeft: 20, topRight: 20 })
        }
        .width('100%').height('100%').backgroundColor('#66000000')
        .justifyContent(FlexAlign.End)
      }
    }
    .width('100%').height('100%')
  }

  @Builder
  questionCard() {
    CardContainer() {
      Column({ space: 12 }) {
        Row({ space: 8 }) {
          TagPill({
            label: QuestionUtil.typeText(this.resolvedType(this.questions[this.index])),
            fg: Tokens.typeColor(this.resolvedType(this.questions[this.index])).fg,
            bg: Tokens.typeColor(this.resolvedType(this.questions[this.index])).bg
          })
          Text(Formatters.scoreText(this.questions[this.index].score) + ' 分')
            .fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
          Blank()
          Text(this.hasVerdict ? '已判定' : '待作答')
            .fontSize(11).fontColor(this.hasVerdict ? Tokens.TEXT_TERTIARY : Tokens.PRIMARY)
        }.width('100%')

        RichContent({ content: this.questions[this.index].stem ? this.questions[this.index].stem : '', fontSize: 16 })

        if (QuestionUtil.isChoice(this.resolvedType(this.questions[this.index]))) {
          Column({ space: 8 }) {
            ForEach(this.questions[this.index].options ? this.questions[this.index].options : [], (option: ExamOption) => {
              Row({ space: 10 }) {
                Text(option.key ? option.key : '')
                  .fontSize(12).fontWeight(FontWeight.Bold)
                  .fontColor(this.isCorrectKey(option.key ? option.key : '') || this.isSelected(option.key ? option.key : '')
                    ? '#FFFFFF' : Tokens.TEXT_SECONDARY)
                  .width(26).height(26).textAlign(TextAlign.Center)
                  .backgroundColor(this.isCorrectKey(option.key ? option.key : '') ? Tokens.SUCCESS
                    : (this.isSelected(option.key ? option.key : '') ? Tokens.PRIMARY : Tokens.SURFACE))
                  .borderRadius(13)
                Text(htmlToText(option.text ? option.text : option.content))
                  .fontSize(15).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
              }
              .width('100%').padding(12)
              .backgroundColor(this.isCorrectKey(option.key ? option.key : '') ? Tokens.SUCCESS_SOFT
                : (this.isSelected(option.key ? option.key : '') ? Tokens.PRIMARY_SOFT : Tokens.SURFACE_ALT))
              .borderRadius(Tokens.RADIUS_MD)
              .onClick(() => { this.choose(option.key ? option.key : ''); })
            }, (option: ExamOption, i: number) => i.toString())
          }.width('100%')
        } else if (QuestionUtil.isAdvanced(this.resolvedType(this.questions[this.index]))) {
          QuestionInteraction({
            question: this.questions[this.index],
            answerJson: this.interactionJson,
            answerText: this.interactionText,
            onChanged: (answerJson: string, answerText: string) => {
              this.interactionJson = answerJson;
              this.interactionText = answerText;
            }
          })
        } else if (QuestionUtil.isEssay(this.resolvedType(this.questions[this.index]))) {
          TextArea({ placeholder: '请输入作答内容', text: this.essayText })
            .width('100%').height(160)
            .backgroundColor(Tokens.SURFACE_ALT)
            .borderRadius(Tokens.RADIUS_MD)
            .enabled(!this.hasVerdict)
            .onChange((v: string) => { this.essayText = v; })
        } else {
          Column({ space: 10 }) {
            ForEach(this.fillInputs, (value: string, blank: number) => {
              TextInput({ placeholder: '第 ' + String(blank + 1) + ' 空', text: value })
                .width('100%').height(46)
                .backgroundColor(Tokens.SURFACE_ALT)
                .borderRadius(Tokens.RADIUS_MD)
                .enabled(!this.hasVerdict)
                .onChange((v: string) => { this.updateFill(blank, v); })
            }, (value: string, blank: number) => blank.toString())
          }.width('100%')
        }
      }.alignItems(HorizontalAlign.Start).width('100%')
    }
  }

  @Builder
  verdictCard() {
    Column({ space: 8 }) {
      if (this.verdictValue < 0) {
        Text('已提交，主观题不自动判分').fontSize(15).fontWeight(FontWeight.Bold).fontColor(Tokens.PRIMARY)
      } else {
        Text(this.verdictValue > 0 ? '回答正确' : '回答错误')
          .fontSize(15).fontWeight(FontWeight.Bold)
          .fontColor(this.verdictValue > 0 ? Tokens.SUCCESS : Tokens.DANGER)
      }
      if (this.verdictValue === 0 && this.expectedText.length > 0) {
        Text('正确答案：' + this.expectedText).fontSize(13).fontColor(Tokens.SUCCESS)
      }
      if (this.verdictAnalysis.length > 0) {
        Column({ space: 4 }) {
          Text('解析').fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
          RichContent({ content: this.verdictAnalysis, fontSize: 13 })
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%').padding(12)
        .backgroundColor(Tokens.SURFACE_ALT)
        .borderRadius(Tokens.RADIUS_MD)
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%').padding(14)
    .backgroundColor(this.verdictValue < 0 ? Tokens.PRIMARY_SOFT
      : (this.verdictValue > 0 ? Tokens.SUCCESS_SOFT : Tokens.DANGER_SOFT))
    .borderRadius(Tokens.RADIUS_LG)
  }
}
