import picker from '@ohos.file.picker';
import { InteractionChoice, InteractionData, InteractionGap, InteractionHotspot, Question } from '../common/model/Models';
import { Tokens } from '../common/theme/Tokens';
import { QuestionUtil } from '../common/util/QuestionUtil';
import { htmlToText } from './RichContent';

interface ImageCompleteInfo {
  width: number;
  height: number;
}

interface ImageHotspotRect {
  key: string;
  left: string;
  top: string;
  width: string;
  height: string;
}

@Component
export struct QuestionInteraction {
  @Prop @Watch('onQuestionChanged') question: Question = {};
  @Prop @Watch('onAnswerJsonChanged') answerJson: string = '';
  @Prop @Watch('onAnswerTextChanged') answerText: string = '';
  onChanged: (answerJson: string, answerText: string) => void = () => {};

  @State orderKeys: string[] = [];
  @State pairLeft: string[] = [];
  @State pairRight: string[] = [];
  @State gapKeys: string[] = [];
  @State gapValues: string[] = [];
  @State selectedKeys: string[] = [];
  @State manualText: string = '';
  @State sliderValue: number = 0;
  @State pointX: number = 0;
  @State pointY: number = 0;
  @State hasPoint: boolean = false;
  @State stageError: boolean = false;
  @State naturalW: number = 0;
  @State naturalH: number = 0;
  @State stageViewWidth: number = 0;
  @State gapToken: string = '';
  @State assocPending: string = '';
  @State assocPairs: string[][] = [];
  @State graphicGapKeys: string[] = [];
  @State graphicGapValues: string[] = [];

  aboutToAppear(): void {
    this.syncFromProps();
  }

  onQuestionChanged(): void {
    this.syncFromProps();
  }

  onAnswerJsonChanged(): void {
    this.syncFromProps();
  }

  onAnswerTextChanged(): void {
    this.manualText = this.answerText ? this.answerText : '';
  }

  private type(): string {
    return QuestionUtil.resolvedType(this.question).toUpperCase();
  }

  private interaction(): InteractionData {
    return this.question.interaction ? this.question.interaction : {};
  }

  private displayContent(value: string): string {
    return htmlToText(value);
  }

  private toChoices(list?: InteractionChoice[]): InteractionChoice[] {
    const result: InteractionChoice[] = [];
    if (!list) return result;
    for (let i = 0; i < list.length; i++) {
      const item = list[i];
      if (item && item.key) {
        result.push({ key: item.key, content: this.displayContent(item.content ? item.content : '') });
      }
    }
    return result;
  }

  private baseItems(): InteractionChoice[] {
    const data = this.interaction();
    if (data.choices && data.choices.length > 0) return this.toChoices(data.choices);
    if (data.items && data.items.length > 0) return this.toChoices(data.items);
    const options: InteractionChoice[] = [];
    const list = this.question.options ? this.question.options : [];
    for (let i = 0; i < list.length; i++) {
      const option = list[i];
      if (option.key) {
        options.push({ key: option.key, content: this.displayContent(option.text ? option.text : (option.content ? option.content : '')) });
      }
    }
    return options;
  }

  private leftItems(): InteractionChoice[] {
    const sets = this.interaction().sets;
    if (sets && sets.length >= 2) return this.toChoices(sets[0].choices);
    const items = this.baseItems();
    const half = Math.ceil(items.length / 2);
    return items.slice(0, half);
  }

  private rightItems(): InteractionChoice[] {
    const sets = this.interaction().sets;
    if (sets && sets.length >= 2) return this.toChoices(sets[1].choices);
    const items = this.baseItems();
    const half = Math.ceil(items.length / 2);
    return items.slice(half);
  }

  private gapItems(): InteractionGap[] {
    if (this.type() === 'INLINE_CHOICE') {
      return [{ key: 'RESPONSE', content: '请选择' }];
    }
    return this.interaction().gaps ? this.interaction().gaps as InteractionGap[] : [];
  }

  private gapChoices(): InteractionChoice[] {
    const data = this.interaction();
    if (data.gapChoices && data.gapChoices.length > 0) return this.toChoices(data.gapChoices);
    if (data.inlineChoices && data.inlineChoices.length > 0) return this.toChoices(data.inlineChoices);
    if (data.choices && data.choices.length > 0) return this.toChoices(data.choices);
    return this.baseItems();
  }

  private hotspotItems(): InteractionChoice[] {
    const data = this.interaction();
    if (data.hotspots && data.hotspots.length > 0) {
      const converted: InteractionChoice[] = [];
      for (let i = 0; i < data.hotspots.length; i++) {
        const spot = data.hotspots[i];
        if (spot.key) converted.push({ key: spot.key, content: this.displayContent(spot.content ? spot.content : '') });
      }
      return converted;
    }
    if (data.hottexts && data.hottexts.length > 0) return this.toChoices(data.hottexts);
    return this.baseItems();
  }

  private stageHotspots(): InteractionHotspot[] {
    const list = this.interaction().hotspots;
    const result: InteractionHotspot[] = [];
    if (!list) return result;
    for (let i = 0; i < list.length; i++) {
      if (list[i].key) result.push(list[i]);
    }
    return result;
  }

  private imageUrl(): string {
    const url = this.interaction().imageUrl;
    return url ? url : '';
  }

  private stageW(): number {
    if (this.naturalW > 0) return this.naturalW;
    const width = this.interaction().imageWidth;
    return width && width > 0 ? width : 1000;
  }

  private stageH(): number {
    if (this.naturalH > 0) return this.naturalH;
    const height = this.interaction().imageHeight;
    return height && height > 0 ? height : 1000;
  }

  private stageAspect(): number {
    return this.stageW() / this.stageH();
  }

  private hasStage(): boolean {
    if (this.stageError) return false;
    if (this.imageUrl().length === 0) return false;
    if (this.type() === 'SELECT_POINT' || this.type() === 'POSITION_OBJECT') return true;
    return this.stageHotspots().length > 0;
  }

  private stageHint(): string {
    switch (this.type()) {
      case 'HOT_SPOT': return '请点击图片中的正确区域：';
      case 'GRAPHIC_ORDER': return '请按正确顺序依次点击图片区域：';
      case 'GRAPHIC_ASSOCIATE': return '请依次点击两个区域建立关联：';
      case 'GRAPHIC_GAP_MATCH': return '请将下方选项匹配到图片区域：';
      case 'SELECT_POINT':
      case 'POSITION_OBJECT': return '请在图片上点击正确位置：';
      default: return '请完成图形作答：';
    }
  }

  private shapeOf(spot: InteractionHotspot): string {
    const shape = (spot.shape ? spot.shape : 'rect').toLowerCase();
    return shape === 'default' ? 'rect' : shape;
  }

  private nums(spot: InteractionHotspot): number[] {
    const result: number[] = [];
    const raw = spot.coords ? spot.coords : '';
    const parts = raw.split(new RegExp('[ ,]+'));
    for (let i = 0; i < parts.length; i++) {
      const value = Number(parts[i]);
      if (!isNaN(value)) result.push(value);
    }
    return result;
  }

  private percent(value: number, total: number): string {
    if (total <= 0) return '0%';
    const ratio = value / total * 100;
    return String(Math.max(0, Math.min(100, ratio))) + '%';
  }

  private rectOf(spot: InteractionHotspot): ImageHotspotRect {
    const values = this.nums(spot);
    if (this.shapeOf(spot) === 'circle') {
      const cx = values.length > 0 ? values[0] : 0;
      const cy = values.length > 1 ? values[1] : 0;
      const r = values.length > 2 ? values[2] : 1;
      return {
        key: spot.key ? spot.key : '',
        left: this.percent(cx - r, this.stageW()),
        top: this.percent(cy - r, this.stageH()),
        width: this.percent(r * 2, this.stageW()),
        height: this.percent(r * 2, this.stageH())
      };
    }
    if (this.shapeOf(spot) === 'ellipse') {
      const cx = values.length > 0 ? values[0] : 0;
      const cy = values.length > 1 ? values[1] : 0;
      const rx = values.length > 2 ? values[2] : 1;
      const ry = values.length > 3 ? values[3] : 1;
      return {
        key: spot.key ? spot.key : '',
        left: this.percent(cx - rx, this.stageW()),
        top: this.percent(cy - ry, this.stageH()),
        width: this.percent(rx * 2, this.stageW()),
        height: this.percent(ry * 2, this.stageH())
      };
    }
    if (this.shapeOf(spot) === 'poly') {
      let minX = this.stageW();
      let minY = this.stageH();
      let maxX = 0;
      let maxY = 0;
      for (let i = 0; i + 1 < values.length; i += 2) {
        if (values[i] < minX) minX = values[i];
        if (values[i] > maxX) maxX = values[i];
        if (values[i + 1] < minY) minY = values[i + 1];
        if (values[i + 1] > maxY) maxY = values[i + 1];
      }
      return {
        key: spot.key ? spot.key : '',
        left: this.percent(minX, this.stageW()),
        top: this.percent(minY, this.stageH()),
        width: this.percent(Math.max(maxX - minX, 1), this.stageW()),
        height: this.percent(Math.max(maxY - minY, 1), this.stageH())
      };
    }
    if (values.length >= 4) {
      return {
        key: spot.key ? spot.key : '',
        left: this.percent(values[0], this.stageW()),
        top: this.percent(values[1], this.stageH()),
        width: this.percent(Math.max(values[2] - values[0], 1), this.stageW()),
        height: this.percent(Math.max(values[3] - values[1], 1), this.stageH())
      };
    }
    return { key: spot.key ? spot.key : '', left: '0%', top: '0%', width: '100%', height: '100%' };
  }

  private parseStringArray(raw: string): string[] {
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

  private parsePairs(raw: string): string[][] {
    const result: string[][] = [];
    if (!raw || raw.length === 0) return result;
    try {
      const parsed = JSON.parse(raw) as Object;
      if (!Array.isArray(parsed)) return result;
      const list = parsed as Object[];
      for (let i = 0; i < list.length; i++) {
        if (Array.isArray(list[i])) {
          const pair = list[i] as Object[];
          if (pair.length >= 2) result.push([String(pair[0]), String(pair[1])]);
        }
      }
    } catch (e) {
      return result;
    }
    return result;
  }

  private parseObjectEntries(raw: string): string[] {
    const result: string[] = [];
    if (!raw || raw.length === 0) return result;
    const re = new RegExp('"([^"]+)"\\s*:\\s*"([^"]*)"', 'g');
    let matched: RegExpExecArray | null = re.exec(raw);
    while (matched !== null) {
      result.push(matched[1]);
      result.push(matched[2]);
      matched = re.exec(raw);
    }
    return result;
  }

  private syncFromProps(): void {
    const type = this.type();
    const raw = this.answerJson ? this.answerJson : '';
    this.manualText = this.answerText ? this.answerText : '';
    this.orderKeys = [];
    this.pairLeft = [];
    this.pairRight = [];
    this.gapKeys = [];
    this.gapValues = [];
    this.selectedKeys = [];
    this.assocPairs = [];
    this.assocPending = '';
    this.gapToken = '';
    this.graphicGapKeys = [];
    this.graphicGapValues = [];
    this.stageError = false;

    if (type === 'ORDER') {
      const saved = this.parseStringArray(raw);
      const items = this.baseItems();
      if (saved.length > 0) {
        this.orderKeys = saved;
      } else {
        for (let i = 0; i < items.length; i++) this.orderKeys.push(items[i].key ? items[i].key : '');
      }
    } else if (type === 'MATCH' || type === 'ASSOCIATE') {
      const saved = this.parsePairs(raw);
      for (let i = 0; i < saved.length; i++) {
        this.pairLeft.push(saved[i][0]);
        this.pairRight.push(saved[i][1]);
      }
    } else if (type === 'GAP_MATCH' || type === 'INLINE_CHOICE' || type === 'GRAPHIC_GAP_MATCH') {
      const entries = this.parseObjectEntries(raw);
      for (let i = 0; i + 1 < entries.length; i += 2) {
        if (type === 'GRAPHIC_GAP_MATCH') {
          this.graphicGapKeys.push(entries[i]);
          this.graphicGapValues.push(entries[i + 1]);
        } else {
          this.gapKeys.push(entries[i]);
          this.gapValues.push(entries[i + 1]);
        }
      }
    } else if (type === 'GRAPHIC_ASSOCIATE') {
      this.assocPairs = this.parsePairs(raw);
    } else if (type === 'SELECT_POINT' || type === 'POSITION_OBJECT') {
      const x = this.numberField(raw, 'x');
      const y = this.numberField(raw, 'y');
      this.hasPoint = x !== null && y !== null;
      if (this.hasPoint) {
        this.pointX = x !== null ? x : 0;
        this.pointY = y !== null ? y : 0;
      }
    } else if (type === 'SLIDER') {
      const value = Number(raw);
      if (!isNaN(value) && raw.length > 0) {
        this.sliderValue = value;
      } else {
        const saved = this.numberField(raw, 'value');
        this.sliderValue = saved !== null ? saved : this.sliderMin();
      }
    } else if (type === 'UPLOAD' || type === 'MEDIA' || type === 'DRAWING'
      || type === 'CUSTOM' || type === 'PCI') {
      this.manualText = this.answerText ? this.answerText : '';
    } else {
      this.selectedKeys = this.parseStringArray(raw);
    }
  }

  private numberField(raw: string, field: string): number | null {
    if (!raw || raw.length === 0) return null;
    const re = new RegExp('"' + field + '"\\s*:\\s*(-?[0-9]+(?:\\.[0-9]+)?)');
    const matched = re.exec(raw);
    if (!matched) return null;
    const value = Number(matched[1]);
    return isNaN(value) ? null : value;
  }

  private emitJson(raw: string): void {
    this.onChanged(raw, '');
  }

  private emitText(text: string): void {
    this.onChanged('', text);
  }

  private pairIndex(leftKey: string): number {
    for (let i = 0; i < this.pairLeft.length; i++) {
      if (this.pairLeft[i] === leftKey) return i;
    }
    return -1;
  }

  private pairRightValue(leftKey: string): string {
    const index = this.pairIndex(leftKey);
    return index >= 0 ? this.pairRight[index] : '';
  }

  private rightIndex(rightKey: string): number {
    const items = this.rightItems();
    for (let i = 0; i < items.length; i++) {
      if (items[i].key === rightKey) return i + 1;
    }
    return -1;
  }

  private rightLabel(rightKey: string): string {
    const items = this.rightItems();
    for (let i = 0; i < items.length; i++) {
      if (items[i].key === rightKey) {
        const content = items[i].content ? items[i].content : '';
        return content.length > 0 ? content : (items[i].key ? items[i].key : '');
      }
    }
    return '请选择';
  }

  private setPair(leftKey: string, rightKey: string): void {
    const left = this.pairLeft.slice();
    const right = this.pairRight.slice();
    const index = this.pairIndex(leftKey);
    if (rightKey.length === 0) {
      if (index >= 0) {
        left.splice(index, 1);
        right.splice(index, 1);
      }
    } else if (index >= 0) {
      right[index] = rightKey;
    } else {
      left.push(leftKey);
      right.push(rightKey);
    }
    this.pairLeft = left;
    this.pairRight = right;
    this.emitPairs();
  }

  private emitPairs(): void {
    const pairs: string[][] = [];
    for (let i = 0; i < this.pairLeft.length; i++) {
      if (this.pairRight[i] && this.pairRight[i].length > 0) {
        pairs.push([this.pairLeft[i], this.pairRight[i]]);
      }
    }
    this.emitJson(JSON.stringify(pairs));
  }

  private gapValue(gapKey: string): string {
    for (let i = 0; i < this.gapKeys.length; i++) {
      if (this.gapKeys[i] === gapKey) return this.gapValues[i];
    }
    return '';
  }

  private setGap(gapKey: string, value: string): void {
    const keys = this.gapKeys.slice();
    const values = this.gapValues.slice();
    let found = false;
    for (let i = 0; i < keys.length; i++) {
      if (keys[i] === gapKey) {
        values[i] = value;
        found = true;
      }
    }
    if (!found) {
      keys.push(gapKey);
      values.push(value);
    }
    this.gapKeys = keys;
    this.gapValues = values;
    this.emitGaps();
  }

  private emitGaps(): void {
    const parts: string[] = [];
    for (let i = 0; i < this.gapKeys.length; i++) {
      if (this.gapValues[i] && this.gapValues[i].length > 0) {
        parts.push(JSON.stringify(this.gapKeys[i]) + ':' + JSON.stringify(this.gapValues[i]));
      }
    }
    this.emitJson('{' + parts.join(',') + '}');
  }

  private graphicGapValue(key: string): string {
    for (let i = 0; i < this.graphicGapKeys.length; i++) {
      if (this.graphicGapKeys[i] === key) return this.graphicGapValues[i];
    }
    return '';
  }

  private setGraphicGap(key: string, value: string): void {
    const keys = this.graphicGapKeys.slice();
    const values = this.graphicGapValues.slice();
    let found = false;
    for (let i = 0; i < keys.length; i++) {
      if (keys[i] === key) {
        values[i] = value;
        found = true;
      }
    }
    if (!found) {
      keys.push(key);
      values.push(value);
    }
    this.graphicGapKeys = keys;
    this.graphicGapValues = values;
    const parts: string[] = [];
    for (let i = 0; i < keys.length; i++) {
      if (values[i] && values[i].length > 0) {
        parts.push(JSON.stringify(keys[i]) + ':' + JSON.stringify(values[i]));
      }
    }
    this.emitJson('{' + parts.join(',') + '}');
  }

  private moveOrder(index: number, delta: number): void {
    const target = index + delta;
    if (target < 0 || target >= this.orderKeys.length) return;
    const next = this.orderKeys.slice();
    const temp = next[index];
    next[index] = next[target];
    next[target] = temp;
    this.orderKeys = next;
    this.emitJson(JSON.stringify(next));
  }

  private toggleKey(key: string): void {
    const next = this.selectedKeys.slice();
    const index = next.indexOf(key);
    if (index >= 0) next.splice(index, 1); else next.push(key);
    this.selectedKeys = next;
    this.emitJson(JSON.stringify(next));
  }

  private isHotspotActive(key: string): boolean {
    if (this.type() === 'GRAPHIC_ASSOCIATE') {
      if (this.assocPending === key) return true;
      for (let i = 0; i < this.assocPairs.length; i++) {
        if (this.assocPairs[i][0] === key || this.assocPairs[i][1] === key) return true;
      }
      return false;
    }
    if (this.type() === 'GRAPHIC_GAP_MATCH') {
      return this.graphicGapValue(key).length > 0;
    }
    return this.selectedKeys.indexOf(key) >= 0;
  }

  private onHotspot(spot: InteractionHotspot): void {
    const key = spot.key ? spot.key : '';
    if (key.length === 0) return;
    if (this.type() === 'GRAPHIC_ASSOCIATE') {
      if (this.assocPending.length === 0) {
        this.assocPending = key;
        return;
      }
      if (this.assocPending === key) {
        this.assocPending = '';
        return;
      }
      const pair: string[] = [this.assocPending, key];
      let exists = false;
      for (let i = 0; i < this.assocPairs.length; i++) {
        const item = this.assocPairs[i];
        if ((item[0] === pair[0] && item[1] === pair[1]) || (item[0] === pair[1] && item[1] === pair[0])) exists = true;
      }
      if (!exists) {
        const next = this.assocPairs.slice();
        next.push(pair);
        this.assocPairs = next;
      }
      this.assocPending = '';
      this.emitJson(JSON.stringify(this.assocPairs));
      return;
    }
    if (this.type() === 'GRAPHIC_GAP_MATCH') {
      if (this.gapToken.length > 0) {
        this.setGraphicGap(key, this.gapToken);
        this.gapToken = '';
      }
      return;
    }
    this.toggleKey(key);
  }

  private onStageClick(event: ClickEvent): void {
    if (this.type() !== 'SELECT_POINT' && this.type() !== 'POSITION_OBJECT') return;
    if (this.stageViewWidth <= 0) return;
    const x = event.x / this.stageViewWidth * this.stageW();
    const y = event.y / (this.stageViewWidth / this.stageAspect()) * this.stageH();
    if (x < 0 || y < 0 || x > this.stageW() || y > this.stageH()) return;
    this.pointX = Math.round(x * 100) / 100;
    this.pointY = Math.round(y * 100) / 100;
    this.hasPoint = true;
    this.emitJson('{"x":' + this.pointX + ',"y":' + this.pointY + '}');
  }

  private confirmPoint(): void {
    this.hasPoint = true;
    this.emitJson('{"x":' + this.pointX + ',"y":' + this.pointY + '}');
  }

  private removePair(index: number): void {
    const next = this.assocPairs.slice();
    next.splice(index, 1);
    this.assocPairs = next;
    this.emitJson(JSON.stringify(next));
  }

  private sliderMin(): number {
    const min = this.interaction().min;
    return min !== undefined ? min : 0;
  }

  private sliderMax(): number {
    const max = this.interaction().max;
    return max !== undefined ? max : 100;
  }

  private sliderStep(): number {
    const step = this.interaction().step;
    return step !== undefined && step > 0 ? step : 1;
  }

  private pickFile(): void {
    const photoPicker = new picker.PhotoViewPicker();
    photoPicker.select({ MIMEType: picker.PhotoViewMIMETypes.IMAGE_TYPE, maxSelectNumber: 1 })
      .then((result: picker.PhotoSelectResult) => {
        if (result.photoUris && result.photoUris.length > 0) {
          const uri = result.photoUris[0];
          this.manualText = uri;
          this.emitText(uri);
        }
      })
      .catch(() => {});
  }

  private manualHint(): string {
    switch (this.type()) {
      case 'UPLOAD': return '请上传作答文件；具体文件由监考端接收并人工评阅。';
      case 'DRAWING': return '请在纸上绘图后拍照上传，或联系监考端。';
      case 'MEDIA': return '请上传音频/视频作答文件。';
      case 'PCI': return '该题为可移植自定义交互，请在支持的客户端中作答。';
      default: return '该题型需要人工评阅，请填写作答说明。';
    }
  }

  private setPointField(value: string, isX: boolean): void {
    const number = Number(value);
    if (isNaN(number)) return;
    if (isX) this.pointX = number; else this.pointY = number;
  }

  @Builder
  orderView() {
    Column({ space: 8 }) {
      Text('请按正确顺序排列：').fontSize(13).fontColor(Tokens.TEXT_SECONDARY)
      ForEach(this.orderKeys, (key: string, index: number) => {
        Row({ space: 8 }) {
          Text(String(index + 1))
            .width(22).height(22).textAlign(TextAlign.Center).borderRadius(11)
            .fontSize(11).fontColor('#FFFFFF').backgroundColor(Tokens.PRIMARY)
          Text(this.contentText(key)).fontSize(14).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
          Text('上移')
            .fontSize(11).fontColor(index === 0 ? Tokens.TEXT_TERTIARY : Tokens.PRIMARY)
            .padding({ left: 8, right: 8, top: 5, bottom: 5 })
            .backgroundColor(Tokens.SURFACE_ALT).borderRadius(6)
            .onClick(() => { this.moveOrder(index, -1); })
          Text('下移')
            .fontSize(11).fontColor(index === this.orderKeys.length - 1 ? Tokens.TEXT_TERTIARY : Tokens.PRIMARY)
            .padding({ left: 8, right: 8, top: 5, bottom: 5 })
            .backgroundColor(Tokens.SURFACE_ALT).borderRadius(6)
            .onClick(() => { this.moveOrder(index, 1); })
        }
        .width('100%').padding(10)
        .backgroundColor(Tokens.SURFACE)
        .borderRadius(8)
        .border({ width: 1, color: Tokens.BORDER })
      }, (key: string, index: number) => index.toString() + key)
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  private contentText(key: string): string {
    const items = this.baseItems();
    for (let i = 0; i < items.length; i++) {
      if (items[i].key === key) {
        const content = items[i].content ? items[i].content : '';
        return content.length > 0 ? content : key;
      }
    }
    return key;
  }

  @Builder
  matchView() {
    Column({ space: 8 }) {
      Text(this.type() === 'MATCH' ? '请将左侧与右侧正确匹配：' : '请选择相互关联的项：')
        .fontSize(13).fontColor(Tokens.TEXT_SECONDARY)
      ForEach(this.leftItems(), (left: InteractionChoice, index: number) => {
        Row({ space: 8 }) {
          Text(this.displayContent(left.content ? left.content : ''))
            .fontSize(14).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
          Select(this.rightOptions())
            .selected(this.rightIndex(this.pairRightValue(left.key ? left.key : '')))
            .value(this.rightLabel(this.pairRightValue(left.key ? left.key : '')))
            .font({ size: 13 })
            .onSelect((index: number) => {
              if (index <= 0) {
                this.setPair(left.key ? left.key : '', '');
                return;
              }
              const right = this.rightItems()[index - 1];
              if (right) this.setPair(left.key ? left.key : '', right.key ? right.key : '');
            })
        }.width('100%').padding(10)
        .backgroundColor(Tokens.SURFACE).borderRadius(8)
        .border({ width: 1, color: Tokens.BORDER })
      }, (left: InteractionChoice, index: number) => index.toString())
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  private rightOptions(): SelectOption[] {
    const options: SelectOption[] = [{ value: '请选择' }];
    const items = this.rightItems();
    for (let i = 0; i < items.length; i++) {
      const content = items[i].content ? items[i].content : '';
      options.push({ value: content.length > 0 ? content : (items[i].key ? items[i].key : '') });
    }
    return options;
  }

  @Builder
  gapView() {
    Column({ space: 8 }) {
      Text('请为每个空选择答案：').fontSize(13).fontColor(Tokens.TEXT_SECONDARY)
      ForEach(this.gapItems(), (gap: InteractionGap, index: number) => {
        Row({ space: 8 }) {
          Text(gap.content && gap.content.length > 0 ? gap.content : (gap.key ? gap.key : ''))
            .fontSize(14).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
          Select(this.gapOptions())
            .selected(this.gapChoiceIndex(this.gapValue(gap.key ? gap.key : '')))
            .value(this.gapChoiceLabel(this.gapValue(gap.key ? gap.key : '')))
            .font({ size: 13 })
            .onSelect((index: number) => {
              const choices = this.gapChoices();
              if (index <= 0) {
                this.setGap(gap.key ? gap.key : '', '');
                return;
              }
              if (index - 1 < choices.length) {
                this.setGap(gap.key ? gap.key : '', choices[index - 1].key ? choices[index - 1].key : '');
              }
            })
        }.width('100%').padding(10)
        .backgroundColor(Tokens.SURFACE).borderRadius(8)
        .border({ width: 1, color: Tokens.BORDER })
      }, (gap: InteractionGap, index: number) => index.toString())
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  private gapOptions(): SelectOption[] {
    const options: SelectOption[] = [{ value: '请选择' }];
    const choices = this.gapChoices();
    for (let i = 0; i < choices.length; i++) {
      const content = choices[i].content ? choices[i].content : '';
      options.push({ value: content.length > 0 ? content : (choices[i].key ? choices[i].key : '') });
    }
    return options;
  }

  private gapChoiceIndex(key: string): number {
    const choices = this.gapChoices();
    for (let i = 0; i < choices.length; i++) {
      if (choices[i].key === key) return i + 1;
    }
    return -1;
  }

  private gapChoiceLabel(key: string): string {
    const choices = this.gapChoices();
    for (let i = 0; i < choices.length; i++) {
      if (choices[i].key === key) {
        const content = choices[i].content ? choices[i].content : '';
        return content.length > 0 ? content : (choices[i].key ? choices[i].key : '');
      }
    }
    return '请选择';
  }

  @Builder
  stageView() {
    Column({ space: 8 }) {
      Text(this.stageHint()).fontSize(13).fontColor(Tokens.TEXT_SECONDARY)
      Stack({ alignContent: Alignment.TopStart }) {
        Image(this.imageUrl())
          .width('100%').height('100%').objectFit(ImageFit.Fill)
          .onComplete((event?: ImageCompleteInfo) => {
            if (event && event.width > 0 && event.height > 0) {
              this.naturalW = event.width;
              this.naturalH = event.height;
            }
          })
          .onError(() => { this.stageError = true; })
        ForEach(this.stageHotspots(), (spot: InteractionHotspot, index: number) => {
          Column()
            .width(this.rectOf(spot).width)
            .height(this.rectOf(spot).height)
            .position({ x: this.rectOf(spot).left, y: this.rectOf(spot).top })
            .backgroundColor(this.isHotspotActive(spot.key ? spot.key : '') ? '#591F5F99' : '#141F5F99')
            .border({
              width: this.isHotspotActive(spot.key ? spot.key : '') ? 2 : 1,
              color: this.isHotspotActive(spot.key ? spot.key : '') ? Tokens.PRIMARY_DEEP : Tokens.PRIMARY
            })
            .borderRadius(this.shapeOf(spot) === 'circle' || this.shapeOf(spot) === 'ellipse' ? 999 : 3)
            .onClick(() => { this.onHotspot(spot); })
        }, (spot: InteractionHotspot, index: number) => spot.key ? spot.key : index.toString())
        if (this.hasPoint) {
          Column()
            .width(16).height(16).borderRadius(8)
            .backgroundColor(Tokens.DANGER)
            .border({ width: 2, color: '#FFFFFF' })
            .position({
              x: this.percent(this.pointX, this.stageW()),
              y: this.percent(this.pointY, this.stageH())
            })
        }
      }
      .width('100%')
      .aspectRatio(this.stageAspect())
      .backgroundColor(Tokens.SURFACE_ALT)
      .borderRadius(8)
      .clip(true)
      .onAreaChange((oldValue: Area, newValue: Area) => {
        this.stageViewWidth = Number(String(newValue.width));
      })
      .onClick((event: ClickEvent) => { this.onStageClick(event); })

      if (this.type() === 'GRAPHIC_GAP_MATCH') {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.gapChoices(), (choice: InteractionChoice, index: number) => {
            Text(choice.content && choice.content.length > 0 ? choice.content : (choice.key ? choice.key : ''))
              .fontSize(13)
              .fontColor(this.gapToken === choice.key ? Tokens.PRIMARY : Tokens.TEXT_PRIMARY)
              .backgroundColor(this.gapToken === choice.key ? Tokens.PRIMARY_SOFT : Tokens.SURFACE)
              .border({ width: 1, color: this.gapToken === choice.key ? Tokens.PRIMARY : Tokens.BORDER_STRONG })
              .borderRadius(16)
              .padding({ left: 12, right: 12, top: 6, bottom: 6 })
              .margin({ right: 8, bottom: 8 })
              .onClick(() => { this.gapToken = this.gapToken === choice.key ? '' : (choice.key ? choice.key : ''); })
          }, (choice: InteractionChoice, index: number) => index.toString())
        }.width('100%')
        Text('先选择下方选项，再点击图片区域完成匹配。').fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
      }

      if (this.type() === 'GRAPHIC_ASSOCIATE') {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.assocPairs, (pair: string[], index: number) => {
            Row({ space: 6 }) {
              Text(this.contentText(pair[0]) + ' ↔ ' + this.contentText(pair[1]))
                .fontSize(12).fontColor(Tokens.TEXT_PRIMARY)
              Text('移除').fontSize(11).fontColor(Tokens.DANGER).onClick(() => { this.removePair(index); })
            }
            .padding({ left: 10, right: 10, top: 5, bottom: 5 })
            .border({ width: 1, color: Tokens.BORDER })
            .borderRadius(14)
            .margin({ right: 8, bottom: 8 })
          }, (pair: string[], index: number) => index.toString())
          if (this.assocPairs.length === 0) {
            Text('依次点击两个区域建立关联。').fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
          }
        }.width('100%')
      }

      if (this.type() === 'SELECT_POINT' || this.type() === 'POSITION_OBJECT') {
        Text('已选坐标：X ' + String(this.hasPoint ? this.pointX : '-') + ' / Y ' + String(this.hasPoint ? this.pointY : '-'))
          .fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  hotspotListView() {
    Column({ space: 8 }) {
      if (this.stageError) {
        Text('图片加载失败，请使用下方备选作答方式。').fontSize(12).fontColor(Tokens.WARNING)
      }
      Text('请选择正确区域/选项：').fontSize(13).fontColor(Tokens.TEXT_SECONDARY)
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.hotspotItems(), (item: InteractionChoice, index: number) => {
          Text(item.content && item.content.length > 0 ? item.content : (item.key ? item.key : ''))
            .fontSize(13)
            .fontColor(this.isHotspotActive(item.key ? item.key : '') ? Tokens.PRIMARY : Tokens.TEXT_PRIMARY)
            .backgroundColor(this.isHotspotActive(item.key ? item.key : '') ? Tokens.PRIMARY_SOFT : Tokens.SURFACE)
            .border({ width: 1, color: this.isHotspotActive(item.key ? item.key : '') ? Tokens.PRIMARY : Tokens.BORDER_STRONG })
            .borderRadius(16)
            .padding({ left: 12, right: 12, top: 6, bottom: 6 })
            .margin({ right: 8, bottom: 8 })
            .onClick(() => { this.toggleKey(item.key ? item.key : ''); })
        }, (item: InteractionChoice, index: number) => index.toString())
      }.width('100%')
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  pointInputView() {
    Column({ space: 8 }) {
      if (this.stageError) {
        Text('图片加载失败，请使用下方备选作答方式。').fontSize(12).fontColor(Tokens.WARNING)
      }
      Text('请在图片上选择位置（无图片时可输入坐标）：').fontSize(13).fontColor(Tokens.TEXT_SECONDARY)
      Row({ space: 10 }) {
        Text('X').fontSize(13).fontColor(Tokens.TEXT_SECONDARY)
        TextInput({ text: String(this.hasPoint ? this.pointX : '') })
          .type(InputType.Number).width(90).height(40)
          .backgroundColor(Tokens.SURFACE_ALT).borderRadius(6)
          .onChange((value: string) => { this.setPointField(value, true); })
        Text('Y').fontSize(13).fontColor(Tokens.TEXT_SECONDARY)
        TextInput({ text: String(this.hasPoint ? this.pointY : '') })
          .type(InputType.Number).width(90).height(40)
          .backgroundColor(Tokens.SURFACE_ALT).borderRadius(6)
          .onChange((value: string) => { this.setPointField(value, false); })
        Text('确认位置')
          .fontSize(12).fontColor(Tokens.PRIMARY)
          .padding({ left: 12, right: 12, top: 8, bottom: 8 })
          .backgroundColor(Tokens.PRIMARY_SOFT).borderRadius(8)
          .onClick(() => { this.confirmPoint(); })
      }.width('100%')
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  sliderView() {
    Column({ space: 6 }) {
      Text('请拖动滑块选择答案：' + String(this.sliderValue)).fontSize(13).fontColor(Tokens.TEXT_SECONDARY)
      Slider({
        value: this.sliderValue,
        min: this.sliderMin(),
        max: this.sliderMax(),
        step: this.sliderStep(),
        style: SliderStyle.OutSet
      })
        .width('100%')
        .onChange((value: number) => {
          this.sliderValue = value;
          this.emitJson(JSON.stringify(value));
        })
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  manualView() {
    Column({ space: 8 }) {
      Text(this.manualHint()).fontSize(13).fontColor(Tokens.TEXT_SECONDARY)
      if (this.type() === 'UPLOAD' || this.type() === 'MEDIA') {
        Row({ space: 10 }) {
          Text(this.type() === 'UPLOAD' ? '选择文件' : '选择音视频文件')
            .fontSize(13).fontColor(Tokens.PRIMARY)
            .padding({ left: 14, right: 14, top: 8, bottom: 8 })
            .backgroundColor(Tokens.PRIMARY_SOFT).borderRadius(8)
            .onClick(() => { this.pickFile(); })
          if (this.manualText.length > 0) {
            Text(this.manualText).fontSize(12).fontColor(Tokens.TEXT_SECONDARY).layoutWeight(1).maxLines(2)
          }
        }.width('100%')
      }
      TextArea({ text: this.manualText, placeholder: '请输入作答内容或说明' })
        .width('100%').height(140)
        .backgroundColor(Tokens.SURFACE_ALT).borderRadius(8)
        .onChange((value: string) => {
          this.manualText = value;
          this.emitText(value);
        })
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  build() {
    Column({ space: 10 }) {
      if (this.type() === 'ORDER') {
        this.orderView()
      } else if (this.type() === 'MATCH' || this.type() === 'ASSOCIATE') {
        this.matchView()
      } else if (this.type() === 'GAP_MATCH' || this.type() === 'INLINE_CHOICE') {
        this.gapView()
      } else if (this.hasStage()) {
        this.stageView()
      } else if (this.type() === 'HOT_TEXT' || this.type() === 'HOT_SPOT'
        || this.type() === 'GRAPHIC_ORDER' || this.type() === 'GRAPHIC_ASSOCIATE'
        || this.type() === 'GRAPHIC_GAP_MATCH') {
        this.hotspotListView()
      } else if (this.type() === 'SELECT_POINT' || this.type() === 'POSITION_OBJECT') {
        this.pointInputView()
      } else if (this.type() === 'SLIDER') {
        this.sliderView()
      } else if (this.type() === 'UPLOAD' || this.type() === 'DRAWING' || this.type() === 'MEDIA'
        || this.type() === 'CUSTOM' || this.type() === 'PCI') {
        this.manualView()
      } else {
        this.manualView()
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}
