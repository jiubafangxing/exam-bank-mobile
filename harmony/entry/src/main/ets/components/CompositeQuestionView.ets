import { ExamOption, Question, QuestionGroupView } from '../common/model/Models';
import { Tokens } from '../common/theme/Tokens';
import { QuestionUtil } from '../common/util/QuestionUtil';
import { RichContent, htmlToText } from './RichContent';
import { QuestionInteraction } from './QuestionInteraction';

interface InlinePart {
  text: string;
  blank: number;
}

@Component
export struct CompositeQuestionView {
  @Prop number: number = 1;
  @Prop group: QuestionGroupView = {};
  @Prop questions: Question[] = [];
  @Prop answerJsons: string[] = [];
  @Prop answerTexts: string[] = [];
  @Prop saveStatuses: string[] = [];
  onQuestionChanged: (question: Question, answerJson: string, answerText: string) => void = () => {};

  private inlineKinds(): string[] {
    return ['CLOZE', 'SEVEN_OUT_OF_FIVE', 'WORD_BANK', 'GRAMMAR_FILL', 'MULTI_BLANK'];
  }

  private materialText(): string {
    return this.group.material ? this.group.material : '';
  }

  private materialFormat(): string {
    return (this.group.materialFormat ? this.group.materialFormat : 'HTML').toUpperCase();
  }

  private audioUrl(): string {
    const caps = this.group.capabilities;
    if (caps && caps.audioUrl && caps.audioUrl.length > 0) return caps.audioUrl;
    const material = this.materialText().trim();
    if (this.materialFormat() === 'AUDIO' && /^https?:/i.test(material)) return material;
    return '';
  }

  private imageUrl(): string {
    const caps = this.group.capabilities;
    if (caps && caps.imageUrl && caps.imageUrl.length > 0) return caps.imageUrl;
    const material = this.materialText().trim();
    if (this.materialFormat() === 'IMAGE' && /^https?:/i.test(material)) return material;
    return '';
  }

  private showMaterial(): boolean {
    if (this.materialText().length === 0) return false;
    if (this.audioUrl().length > 0 || this.imageUrl().length > 0) return true;
    return this.materialFormat() === 'HTML' || this.materialFormat() === 'TEXT' || this.materialFormat() === 'MIXED';
  }

  private kindText(): string {
    const kind = (this.group.kind ? this.group.kind : '').toUpperCase();
    switch (kind) {
      case 'CLOZE': return '完形填空';
      case 'READING': return '阅读理解';
      case 'SEVEN_OUT_OF_FIVE': return '七选五';
      case 'WORD_BANK': return '选词填空';
      case 'GRAMMAR_FILL': return '语法填空';
      case 'PROOFREAD': return '短文改错';
      case 'INFO_MATCH': return '信息匹配';
      case 'LISTENING': return '听力套题';
      case 'CHART': return '图表/数据题';
      case 'MATERIAL_ANALYSIS': return '材料分析';
      case 'CASE_ANALYSIS': return '案例分析';
      case 'EXPERIMENT': return '实验探究';
      case 'CALCULATION': return '计算/综合计算';
      case 'TASK_READING': return '任务型阅读';
      case 'PROJECT': return '项目式/情境综合';
      case 'MULTI_BLANK': return '多空填空';
      case 'MATCH_GROUP': return '连线/匹配题组';
      case 'CUSTOM_GROUP': return '自定义题组';
      default: return kind.length > 0 ? (this.group.kind ? this.group.kind : '') : '题组';
    }
  }

  private saveText(): string {
    if (this.saveStatuses.length === 0) return '待保存';
    let saving = false;
    let error = false;
    let saved = 0;
    for (let i = 0; i < this.saveStatuses.length; i++) {
      if (this.saveStatuses[i] === 'saving') saving = true;
      if (this.saveStatuses[i] === 'error') error = true;
      if (this.saveStatuses[i] === 'saved') saved++;
    }
    if (saving) return '保存中';
    if (error) return '保存失败';
    if (saved === this.saveStatuses.length) return '已保存';
    return '待保存';
  }

  private inlineParts(): InlinePart[] {
    const material = htmlToText(this.materialText()).replace(/\s+/g, ' ').trim();
    const parts: InlinePart[] = [];
    const re = new RegExp('\\{\\{\\s*(\\d+)\\s*\\}\\}', 'g');
    let last = 0;
    let matched: RegExpExecArray | null = re.exec(material);
    while (matched !== null) {
      if (matched.index > last) {
        parts.push({ text: material.substring(last, matched.index), blank: -1 });
      }
      parts.push({ text: '', blank: Number(matched[1]) - 1 });
      last = re.lastIndex;
      matched = re.exec(material);
    }
    if (last < material.length) parts.push({ text: material.substring(last), blank: -1 });
    return parts;
  }

  private inlineMode(): boolean {
    if (this.inlineKinds().indexOf((this.group.kind ? this.group.kind : '').toUpperCase()) < 0) return false;
    const parts = this.inlineParts();
    for (let i = 0; i < parts.length; i++) {
      if (parts[i].blank >= 0) return true;
    }
    return false;
  }

  private blankQuestion(blank: number): Question | null {
    if (blank >= 0 && blank < this.questions.length) return this.questions[blank];
    return null;
  }

  private answerJsonAt(index: number): string {
    return index >= 0 && index < this.answerJsons.length ? this.answerJsons[index] : '';
  }

  private answerTextAt(index: number): string {
    return index >= 0 && index < this.answerTexts.length ? this.answerTexts[index] : '';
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

  private selectedKeys(question: Question, index: number): string[] {
    return this.parseArray(this.answerJsonAt(index));
  }

  private isSelected(question: Question, index: number, key: string): boolean {
    return this.selectedKeys(question, index).indexOf(key) >= 0;
  }

  private onChoice(question: Question, index: number, key: string): void {
    const keys = this.selectedKeys(question, index);
    if ((question.type ? question.type : '').toUpperCase() === 'MULTIPLE') {
      const pos = keys.indexOf(key);
      if (pos >= 0) keys.splice(pos, 1); else keys.push(key);
    } else {
      keys.splice(0, keys.length, key);
    }
    this.onQuestionChanged(question, JSON.stringify(keys), this.answerTextAt(index));
  }

  private firstValue(question: Question, index: number): string {
    const values = this.parseArray(this.answerJsonAt(index));
    return values.length > 0 ? values[0] : '';
  }

  private onInlineSelect(question: Question, index: number, key: string): void {
    if (key.length > 0) this.onQuestionChanged(question, JSON.stringify([key]), this.answerTextAt(index));
  }

  private onInlineFill(question: Question, index: number, value: string): void {
    const values = this.parseArray(this.answerJsonAt(index));
    const size = Math.max(question.blanks ? question.blanks : 1, 1);
    const next: string[] = [];
    for (let i = 0; i < size; i++) next.push(i < values.length ? values[i] : '');
    next[0] = value;
    this.onQuestionChanged(question, JSON.stringify(next), this.answerTextAt(index));
  }

  private onFill(question: Question, index: number, blank: number, value: string): void {
    const values = this.parseArray(this.answerJsonAt(index));
    const size = Math.max(question.blanks ? question.blanks : 1, blank + 1, 1);
    const next: string[] = [];
    for (let i = 0; i < size; i++) next.push(i < values.length ? values[i] : '');
    next[blank] = value;
    this.onQuestionChanged(question, JSON.stringify(next), this.answerTextAt(index));
  }

  private fillValue(question: Question, index: number, blank: number): string {
    const values = this.parseArray(this.answerJsonAt(index));
    return blank < values.length ? values[blank] : '';
  }

  private optionSelectIndex(question: Question, index: number): number {
    const options = question.options ? question.options : [];
    const value = this.firstValue(question, index);
    for (let i = 0; i < options.length; i++) {
      if (options[i].key === value) return i + 1;
    }
    return -1;
  }

  private optionLabel(question: Question, index: number): string {
    const options = question.options ? question.options : [];
    const value = this.firstValue(question, index);
    for (let i = 0; i < options.length; i++) {
      if (options[i].key === value) {
        const text = htmlToText(options[i].text ? options[i].text : (options[i].content ? options[i].content : ''));
        return text.length > 0 ? text : (options[i].key ? options[i].key : '');
      }
    }
    return '请选择';
  }

  private optionSelects(question: Question): SelectOption[] {
    const result: SelectOption[] = [{ value: '请选择' }];
    const options = question.options ? question.options : [];
    for (let i = 0; i < options.length; i++) {
      const text = htmlToText(options[i].text ? options[i].text : (options[i].content ? options[i].content : ''));
      result.push({ value: text.length > 0 ? text : (options[i].key ? options[i].key : '') });
    }
    return result;
  }


  private blankType(blank: number): string {
    const question = this.blankQuestion(blank);
    return question && question.type ? question.type.toUpperCase() : '';
  }

  private blankFirstValue(blank: number): string {
    const question = this.blankQuestion(blank);
    return question ? this.firstValue(question, blank) : '';
  }

  private blankSelects(blank: number): SelectOption[] {
    const question = this.blankQuestion(blank);
    return question ? this.optionSelects(question) : [{ value: '请选择' }];
  }

  private blankSelectIndex(blank: number): number {
    const question = this.blankQuestion(blank);
    return question ? this.optionSelectIndex(question, blank) : -1;
  }

  private blankSelectLabel(blank: number): string {
    const question = this.blankQuestion(blank);
    return question ? this.optionLabel(question, blank) : '请选择';
  }

  @Builder
  inlineView() {
    Column({ space: 10 }) {
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.inlineParts(), (part: InlinePart, index: number) => {
          if (part.blank < 0) {
            Text(part.text).fontSize(16).fontColor(Tokens.TEXT_PRIMARY).lineHeight(28)
          } else if (this.blankQuestion(part.blank)) {
            if (this.blankType(part.blank) !== 'FILL') {
              Select(this.blankSelects(part.blank))
                .selected(this.blankSelectIndex(part.blank))
                .value(this.blankSelectLabel(part.blank))
                .font({ size: 13 })
                .margin({ left: 4, right: 4 })
                .onSelect((selected: number) => {
                  const target = this.blankQuestion(part.blank);
                  if (!target) return;
                  const options = target.options ? target.options : [];
                  if (selected > 0 && selected - 1 < options.length) {
                    const option = options[selected - 1];
                    this.onInlineSelect(target, part.blank, option.key ? option.key : '');
                  }
                })
            } else {
              TextInput({ text: this.blankFirstValue(part.blank), placeholder: '填写答案' })
                .width(120).height(36).fontSize(14)
                .backgroundColor(Tokens.SURFACE)
                .border({ width: 1, color: Tokens.BORDER_STRONG })
                .borderRadius(6)
                .margin({ left: 4, right: 4 })
                .onChange((value: string) => {
                  const target = this.blankQuestion(part.blank);
                  if (target) this.onInlineFill(target, part.blank, value);
                })
            }
          }
        }, (part: InlinePart, index: number) => index.toString())
      }.width('100%')
      Column({ space: 5 }) {
        ForEach(this.questions, (question: Question, index: number) => {
          if (question.stem && question.stem.length > 0) {
            Row({ space: 8 }) {
              Text('第 ' + String(index + 1) + ' 空').fontSize(12).fontColor(Tokens.PRIMARY)
              RichContent({ content: question.stem ? question.stem : '', fontSize: 13 })
            }.width('100%').alignItems(VerticalAlign.Top)
          }
        }, (question: Question, index: number) => index.toString())
      }
      .width('100%')
      .margin({ top: 10 })
      .padding({ top: 10 })
      .border({ width: { top: 1 }, color: Tokens.BORDER, style: BorderStyle.Dashed })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 16, bottom: 12 })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  subQuestion(question: Question, index: number) {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Text(String(index + 1))
          .width(22).height(22).textAlign(TextAlign.Center)
          .fontSize(11).fontWeight(FontWeight.Bold)
          .fontColor(Tokens.PRIMARY).backgroundColor(Tokens.PRIMARY_SOFT)
          .borderRadius(11)
        Text(QuestionUtil.typeText(QuestionUtil.resolvedType(question)))
          .fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
        Blank()
        Text(String(question.score ? question.score : 0) + ' 分')
          .fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
      }.width('100%')

      if (question.stem && question.stem.length > 0) {
        RichContent({ content: question.stem ? question.stem : '', fontSize: 15 })
      }

      if (QuestionUtil.isAdvanced(QuestionUtil.resolvedType(question))) {
        QuestionInteraction({
          question: question,
          answerJson: this.answerJsonAt(index),
          answerText: this.answerTextAt(index),
          onChanged: (answerJson: string, answerText: string) => {
            this.onQuestionChanged(question, answerJson, answerText);
          }
        })
      } else if (QuestionUtil.isChoice(QuestionUtil.resolvedType(question))) {
        Column({ space: 8 }) {
          ForEach(question.options ? question.options : [], (option: ExamOption, optionIndex: number) => {
            Row({ space: 10 }) {
              Text(option.key ? option.key : '')
                .width(24).height(24).textAlign(TextAlign.Center).borderRadius(12)
                .fontSize(11).fontWeight(FontWeight.Bold)
                .fontColor(this.isSelected(question, index, option.key ? option.key : '') ? '#FFFFFF' : Tokens.TEXT_SECONDARY)
                .backgroundColor(this.isSelected(question, index, option.key ? option.key : '') ? Tokens.PRIMARY : Tokens.SURFACE_ALT)
              Text(htmlToText(option.text ? option.text : option.content))
                .fontSize(14).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
            }
            .width('100%').padding(10)
            .backgroundColor(this.isSelected(question, index, option.key ? option.key : '') ? Tokens.PRIMARY_SOFT : Tokens.SURFACE)
            .border({
              width: 1,
              color: this.isSelected(question, index, option.key ? option.key : '') ? Tokens.PRIMARY : Tokens.BORDER
            })
            .borderRadius(8)
            .onClick(() => { this.onChoice(question, index, option.key ? option.key : ''); })
          }, (option: ExamOption, optionIndex: number) => optionIndex.toString())
        }.width('100%')
      } else if ((question.type ? question.type : '').toUpperCase() === 'FILL') {
        Column({ space: 8 }) {
          ForEach(this.fillBlankIndexes(question), (blank: number) => {
            Row({ space: 8 }) {
              Text('第' + String(blank + 1) + '空').fontSize(12).fontColor(Tokens.TEXT_SECONDARY).width(54)
              TextInput({ text: this.fillValue(question, index, blank), placeholder: '请输入答案' })
                .layoutWeight(1).height(40).fontSize(14)
                .backgroundColor(Tokens.SURFACE_ALT).borderRadius(6)
                .onChange((value: string) => { this.onFill(question, index, blank, value); })
            }.width('100%')
          }, (blank: number) => blank.toString())
        }.width('100%')
      } else {
        TextArea({ text: this.answerTextAt(index), placeholder: '请输入作答内容' })
          .width('100%').height(120).fontSize(14)
          .backgroundColor(Tokens.SURFACE_ALT).borderRadius(8)
          .onChange((value: string) => {
            this.onQuestionChanged(question, this.answerJsonAt(index), value);
          })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ top: 12, bottom: 12 })
    .border({ width: { bottom: 1 }, color: Tokens.BORDER, style: BorderStyle.Dashed })
  }

  private fillBlankIndexes(question: Question): number[] {
    const count = Math.max(question.blanks ? question.blanks : 1, 1);
    const result: number[] = [];
    for (let i = 0; i < count; i++) result.push(i);
    return result;
  }

  build() {
    Column() {
      Row({ space: 8 }) {
        Text('第 ' + String(this.number) + ' 题').fontSize(15).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
        Text(this.group.title && this.group.title.length > 0 ? this.group.title : this.kindText())
          .fontSize(11).fontColor(Tokens.SKY)
          .backgroundColor(Tokens.SKY_SOFT).borderRadius(Tokens.RADIUS_PILL)
          .padding({ left: 8, right: 8, top: 3, bottom: 3 })
        Blank()
        Text(this.saveText()).fontSize(11).fontColor(Tokens.TEXT_TERTIARY)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 14, bottom: 4 })

      if (this.showMaterial()) {
        Column({ space: 6 }) {
          if (this.group.title && this.group.title.length > 0) {
            Text(this.group.title).fontSize(14).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
          }
          if (this.audioUrl().length > 0) {
            Column({ space: 4 }) {
              Text('音频材料').fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
              Text(this.audioUrl()).fontSize(11).fontColor(Tokens.PRIMARY).maxLines(2)
            }.width('100%').padding(10).backgroundColor(Tokens.PRIMARY_SOFT).borderRadius(8)
          } else if (this.imageUrl().length > 0) {
            Image(this.imageUrl()).width('100%').height(200).borderRadius(8).objectFit(ImageFit.Contain)
          } else {
            RichContent({ content: this.materialText(), fontSize: 15 })
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 16, right: 16, top: 8 })
        .padding(12)
        .backgroundColor(Tokens.SURFACE_ALT)
        .borderRadius(10)
      }

      if (this.inlineMode()) {
        this.inlineView()
      } else {
        Column() {
          ForEach(this.questions, (question: Question, index: number) => {
            this.subQuestion(question, index)
          }, (question: Question, index: number) => (question.paperQuestionId ? question.paperQuestionId : index.toString()))
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 8 })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .backgroundColor(Tokens.SURFACE)
    .borderRadius(Tokens.RADIUS_LG + 2)
    .border({ width: 1, color: Tokens.BORDER })
    .shadow({ radius: 18, color: Tokens.SHADOW_CARD_COLOR, offsetX: 0, offsetY: 6 })
  }
}
