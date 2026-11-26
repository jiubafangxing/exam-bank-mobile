import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import common from '@ohos.app.ability.common';
import window from '@ohos.window';
import { repo } from '../common/repo/CandidateRepository';
import { SessionStore } from '../common/storage/SessionStore';
import {
  AttemptState, ExamOption, ExamRouteParams, Question, QuestionGroupView,
  SaveAnswerRequest, User
} from '../common/model/Models';
import { Tokens } from '../common/theme/Tokens';
import { Formatters } from '../common/util/Formatters';
import { QuestionUtil } from '../common/util/QuestionUtil';
import { CardContainer, LoadingView, ErrorBanner, TagPill } from '../components/Common';
import { RichContent, htmlToText } from '../components/RichContent';
import { QuestionInteraction } from '../components/QuestionInteraction';
import { CompositeQuestionView } from '../components/CompositeQuestionView';

interface QuestionUnit {
  key: string;
  group: QuestionGroupView | null;
  indexes: number[];
}

@Entry
@Component
struct ExamTakingPage {
  @State attempt: AttemptState = {};
  @State questions: Question[] = [];
  @State units: QuestionUnit[] = [];
  @State currentUnitIndex: number = 0;
  @State remaining: number = 0;
  @State answerJsons: string[] = [];
  @State answerTexts: string[] = [];
  @State flags: boolean[] = [];
  @State fillValues: string[][] = [];
  @State saveStatuses: string[] = [];
  @State loaded: boolean = false;
  @State error: string = '';
  @State submitting: boolean = false;
  @State showSheet: boolean = false;
  @State warningText: string = '';
  @State locked: boolean = false;
  @State lockRemaining: number = 0;
  @State fullscreenRequired: boolean = false;
  @State enteredFullscreen: boolean = true;
  @State watermarkEnabled: boolean = false;
  @State watermarkText: string = '';
  @State displayName: string = '考生';

  private countdownId: number = -1;
  private heartbeatId: number = -1;
  private lockTimerId: number = -1;
  private debounceIds: number[] = [];
  private localDeadline: number = 0;
  private autoSubmitting: boolean = false;
  private lastEventTypes: string[] = [];
  private lastEventTimes: number[] = [];
  private deviceId: string = '';
  private heartbeatSeconds: number = 30;
  private autoSubmitted: boolean = false;

  aboutToAppear(): void {
    this.initIdentity();
    this.load();
  }

  aboutToDisappear(): void {
    this.stopTimers();
    this.reportEvent('APP_SWITCH', 'page-disappear');
    this.restoreWindow();
  }

  onPageShow(): void {
    this.reportEvent('FOCUS', 'page-show');
  }

  onPageHide(): void {
    this.reportEvent('APP_SWITCH', 'page-hide');
  }

  private initIdentity(): void {
    if (SessionStore.userJson) {
      try {
        const user = JSON.parse(SessionStore.userJson) as User;
        this.displayName = user.realName ? user.realName : (user.username ? user.username : '考生');
      } catch (e) {
        this.displayName = '考生';
      }
    }
    const context = getContext(this) as common.UIAbilityContext;
    SessionStore.deviceId(context).then((id: string) => {
      this.deviceId = id;
      SessionStore.deviceIdValue = id;
      const date = new Date();
      this.watermarkText = this.displayName + ' · ' + id.substring(Math.max(0, id.length - 6))
        + ' · ' + (date.getMonth() + 1) + '/' + date.getDate();
    }).catch(() => {
      this.watermarkText = this.displayName;
    });
  }

  async load(): Promise<void> {
    const params = router.getParams() as ExamRouteParams;
    const examId = params && params.examId ? params.examId : '';
    try {
      const data = await repo.startExam(examId);
      this.applyState(data);
      if (data.status === 'SUBMITTED' || data.status === 'GRADED') {
        router.replaceUrl({ url: 'pages/ResultPage', params: { attemptId: data.attemptId } });
        return;
      }
      this.loaded = true;
      this.startTimers();
      this.reportEvent('FOCUS', 'exam-loaded');
    } catch (e) {
      this.error = (e as Error).message;
      this.loaded = true;
    }
  }

  private applyState(data: AttemptState): void {
    this.attempt = data;
    const qs = data.questions ? data.questions : [];
    this.questions = qs;
    const js: string[] = [];
    const ts: string[] = [];
    const fs: boolean[] = [];
    const st: string[] = [];
    const fv: string[][] = [];
    for (let i = 0; i < qs.length; i++) {
      js.push('');
      ts.push('');
      fs.push(false);
      st.push('pending');
      const blanks = qs[i].blanks ? qs[i].blanks as number : 1;
      const row: string[] = [];
      for (let b = 0; b < Math.max(blanks, 1); b++) row.push('');
      fv.push(row);
    }
    const answers = data.answers ? data.answers : [];
    for (let a = 0; a < answers.length; a++) {
      const item = answers[a];
      const index = this.indexOfQuestion(qs, item.paperQuestionId ? item.paperQuestionId : '');
      if (index < 0) continue;
      js[index] = item.answerJson ? item.answerJson : '';
      ts[index] = item.answerText ? item.answerText : '';
      fs[index] = item.flagged === true;
      st[index] = 'saved';
      if (qs[index].type === 'FILL' && item.answerJson) {
        try {
          const arr = JSON.parse(item.answerJson) as string[];
          for (let k = 0; k < arr.length && k < fv[index].length; k++) fv[index][k] = String(arr[k]);
        } catch (e) {
          // ignore malformed legacy values
        }
      }
    }
    this.answerJsons = js;
    this.answerTexts = ts;
    this.flags = fs;
    this.saveStatuses = st;
    this.fillValues = fv;
    this.units = this.buildUnits(qs);
    this.currentUnitIndex = 0;
    this.remaining = Math.max(Math.floor((Number(data.deadlineEpochMillis ? data.deadlineEpochMillis : '0')
      - Number(data.serverEpochMillis ? data.serverEpochMillis : '0')) / 1000), 0);
    const antiCheat = data.antiCheat;
    this.fullscreenRequired = antiCheat !== undefined && antiCheat.fullscreenRequired === true;
    this.watermarkEnabled = antiCheat !== undefined && antiCheat.watermark === true;
    this.heartbeatSeconds = antiCheat !== undefined && antiCheat.heartbeatIntervalSeconds !== undefined
      && antiCheat.heartbeatIntervalSeconds > 0 ? antiCheat.heartbeatIntervalSeconds : 30;
    this.enteredFullscreen = !this.fullscreenRequired;
    this.locked = data.locked === true;
    if (this.locked && data.lockedUntil) this.startLockCountdown(data.lockedUntil);
  }

  private indexOfQuestion(list: Question[], paperQuestionId: string): number {
    for (let i = 0; i < list.length; i++) {
      if (list[i].paperQuestionId === paperQuestionId) return i;
    }
    return -1;
  }

  private buildUnits(qs: Question[]): QuestionUnit[] {
    const result: QuestionUnit[] = [];
    const seen: string[] = [];
    for (let i = 0; i < qs.length; i++) {
      const group = qs[i].group;
      if (group && group.groupNo) {
        if (seen.indexOf(group.groupNo) >= 0) continue;
        seen.push(group.groupNo);
        const indexes: number[] = [];
        for (let j = 0; j < qs.length; j++) {
          if (qs[j].group && qs[j].group?.groupNo === group.groupNo) indexes.push(j);
        }
        result.push({ key: 'G:' + group.groupNo, group: group, indexes: indexes });
      } else {
        result.push({ key: 'Q:' + (qs[i].paperQuestionId ? qs[i].paperQuestionId : i), group: null, indexes: [i] });
      }
    }
    return result;
  }

  private startTimers(): void {
    this.stopTimers();
    this.localDeadline = Date.now() + this.remaining * 1000;
    this.countdownId = setInterval(() => {
      const remain = Math.floor((this.localDeadline - Date.now()) / 1000);
      this.remaining = Math.max(remain, 0);
      if (remain <= 0 && !this.autoSubmitting) {
        this.autoSubmitting = true;
        this.doSubmit(true);
      }
    }, 1000);
    this.heartbeatId = setInterval(() => { this.heartbeat(); }, this.heartbeatSeconds * 1000);
  }

  private stopTimers(): void {
    if (this.countdownId >= 0) { clearInterval(this.countdownId); this.countdownId = -1; }
    if (this.heartbeatId >= 0) { clearInterval(this.heartbeatId); this.heartbeatId = -1; }
    if (this.lockTimerId >= 0) { clearInterval(this.lockTimerId); this.lockTimerId = -1; }
  }

  private async heartbeat(): Promise<void> {
    try {
      const data = await repo.heartbeat(this.attempt.attemptId ? this.attempt.attemptId : '');
      this.remaining = data.remainingSeconds !== undefined ? data.remainingSeconds : this.remaining;
      this.localDeadline = Date.now() + this.remaining * 1000;
      if (data.riskScore !== undefined && data.riskScore >= 20) {
        this.warningText = data.warning ? data.warning : '检测到异常操作，请遵守考试纪律';
      } else if (!this.locked) {
        this.warningText = '';
      }
      if (data.locked === true) {
        this.locked = true;
        if (data.lockedUntil) this.startLockCountdown(data.lockedUntil);
      }
      this.applyActions(data.actions, data.warning);
    } catch (e) {
      // 心跳失败不打断考试，下一次继续
    }
  }

  private applyActions(actions?: string[], warning?: string): void {
    if (!actions) return;
    for (let i = 0; i < actions.length; i++) {
      if (actions[i] === 'AUTO_SUBMIT' && !this.autoSubmitted) {
        this.locked = true;
        this.warningText = warning ? warning : '检测到严重违规，系统将自动交卷';
        this.doSubmit(true);
      }
    }
  }

  private startLockCountdown(until: string): void {
    if (this.lockTimerId >= 0) { clearInterval(this.lockTimerId); this.lockTimerId = -1; }
    let target = Date.parse(until);
    if (isNaN(target)) {
      const numeric = Number(until);
      target = isNaN(numeric) ? Date.now() + 60000 : numeric;
    }
    const tick = () => {
      this.lockRemaining = Math.max(Math.ceil((target - Date.now()) / 1000), 0);
      if (this.lockRemaining <= 0) {
        this.locked = false;
        if (this.lockTimerId >= 0) { clearInterval(this.lockTimerId); this.lockTimerId = -1; }
        this.heartbeat();
      }
    };
    tick();
    this.lockTimerId = setInterval(tick, 1000);
  }

  private async enterFullscreen(): Promise<void> {
    this.enteredFullscreen = true;
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const win = await window.getLastWindow(context);
      await win.setWindowSystemBarEnable([]);
    } catch (e) {
      // 无法进入全屏时保留概念遮罩，继续作答
    }
  }

  private restoreWindow(): void {
    if (this.fullscreenRequired) {
      const context = getContext(this) as common.UIAbilityContext;
      window.getLastWindow(context).then((win: window.Window) => {
        win.setWindowSystemBarEnable(['status', 'navigation']);
      }).catch(() => {});
    }
  }

  private selectedKeys(index: number): string[] {
    const raw = this.answerJsons[index];
    if (!raw) return [];
    try {
      const parsed = JSON.parse(raw) as Object;
      if (!Array.isArray(parsed)) return [];
      const list = parsed as Object[];
      const result: string[] = [];
      for (let i = 0; i < list.length; i++) result.push(String(list[i]));
      return result;
    } catch (e) {
      return [];
    }
  }

  private isSelected(index: number, key: string): boolean {
    return this.selectedKeys(index).indexOf(key) >= 0;
  }

  private choose(index: number, question: Question, key: string): void {
    let keys = this.selectedKeys(index);
    if ((question.type ? question.type : '').toUpperCase() === 'MULTIPLE') {
      const pos = keys.indexOf(key);
      if (pos >= 0) keys.splice(pos, 1); else keys.push(key);
    } else {
      keys = [key];
    }
    const arr = this.answerJsons.slice();
    arr[index] = JSON.stringify(keys);
    this.answerJsons = arr;
    this.queueSave(index);
  }

  private updateFill(index: number, blank: number, value: string): void {
    const all = this.fillValues.slice();
    const row = all[index].slice();
    row[blank] = value;
    all[index] = row;
    this.fillValues = all;
    const arr = this.answerJsons.slice();
    arr[index] = JSON.stringify(row);
    this.answerJsons = arr;
    this.queueSave(index);
  }

  private updateEssay(index: number, text: string): void {
    const arr = this.answerTexts.slice();
    arr[index] = text;
    this.answerTexts = arr;
    this.queueSave(index);
  }

  private toggleFlag(index: number): void {
    const arr = this.flags.slice();
    arr[index] = !arr[index];
    this.flags = arr;
    this.queueSave(index);
  }

  private onQuestionChanged(question: Question, answerJson: string, answerText: string): void {
    const index = this.indexOfQuestion(this.questions, question.paperQuestionId ? question.paperQuestionId : '');
    if (index < 0) return;
    const js = this.answerJsons.slice();
    const ts = this.answerTexts.slice();
    js[index] = answerJson;
    ts[index] = answerText;
    this.answerJsons = js;
    this.answerTexts = ts;
    this.queueSave(index);
  }

  private queueSave(index: number): void {
    const st = this.saveStatuses.slice();
    st[index] = 'pending';
    this.saveStatuses = st;
    if (this.debounceIds[index]) clearTimeout(this.debounceIds[index]);
    this.debounceIds[index] = setTimeout(() => { this.saveNow(index); }, 500);
  }

  private async saveNow(index: number): Promise<void> {
    const question = this.questions[index];
    if (!question) return;
    const st = this.saveStatuses.slice();
    st[index] = 'saving';
    this.saveStatuses = st;
    const body: SaveAnswerRequest = {
      answerJson: this.answerJsons[index] ? this.answerJsons[index] : null,
      answerText: this.answerTexts[index] ? this.answerTexts[index] : null,
      flagged: this.flags[index] === true
    };
    try {
      await repo.saveAnswer(
        this.attempt.attemptId ? this.attempt.attemptId : '',
        question.paperQuestionId ? question.paperQuestionId : '',
        body
      );
      const done = this.saveStatuses.slice();
      done[index] = 'saved';
      this.saveStatuses = done;
    } catch (e) {
      const failed = this.saveStatuses.slice();
      failed[index] = 'error';
      this.saveStatuses = failed;
      if ((e as Error).message.indexOf('锁定') >= 0) {
        this.locked = true;
        this.warningText = (e as Error).message;
        this.heartbeat();
      }
    }
  }

  private async flushAll(): Promise<void> {
    for (let i = 0; i < this.questions.length; i++) {
      if (this.saveStatuses[i] !== 'saved') {
        await this.saveNow(i);
      }
    }
  }

  private confirmSubmit(): void {
    AlertDialog.show({
      title: '交卷确认',
      message: '交卷后不可再修改答案，确认交卷？',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: { value: '确认交卷', action: () => { this.doSubmit(false); } }
    });
  }

  private async doSubmit(auto: boolean): Promise<void> {
    if (this.submitting) return;
    this.submitting = true;
    if (auto) this.autoSubmitted = true;
    try {
      for (let i = 0; i < this.debounceIds.length; i++) {
        if (this.debounceIds[i]) clearTimeout(this.debounceIds[i]);
      }
      await this.flushAll();
      await repo.submit(this.attempt.attemptId ? this.attempt.attemptId : '');
      this.stopTimers();
      promptAction.showToast({ message: auto ? '时间到，已自动交卷' : '交卷成功' });
      router.replaceUrl({ url: 'pages/ResultPage', params: { attemptId: this.attempt.attemptId } });
    } catch (e) {
      this.autoSubmitting = false;
      this.autoSubmitted = false;
      promptAction.showToast({ message: '交卷失败，请重试：' + (e as Error).message });
    } finally {
      this.submitting = false;
    }
  }

  private severityOf(type: string): string {
    if (type === 'SCREENSHOT' || type === 'DEVTOOLS_OPEN' || type === 'FACE_MISSING'
      || type === 'FACE_MISMATCH' || type === 'DEVICE_CHANGE') return 'HIGH';
    if (type === 'APP_SWITCH' || type === 'FULLSCREEN_EXIT' || type === 'COPY' || type === 'PASTE'
      || type === 'CUT' || type === 'HEARTBEAT_MISS' || type === 'NETWORK_LOST') return 'MEDIUM';
    return 'LOW';
  }

  private reportEvent(type: string, detail: string): void {
    const attemptId = this.attempt.attemptId ? this.attempt.attemptId : '';
    if (attemptId.length === 0) return;
    const now = Date.now();
    let index = this.lastEventTypes.indexOf(type);
    if (index >= 0 && now - this.lastEventTimes[index] < 1000) return;
    if (index < 0) {
      this.lastEventTypes.push(type);
      this.lastEventTimes.push(now);
    } else {
      const times = this.lastEventTimes.slice();
      times[index] = now;
      this.lastEventTimes = times;
    }
    repo.reportEvent(attemptId, {
      eventType: type,
      clientTime: String(now),
      detail: detail,
      severity: this.severityOf(type),
      source: 'HARMONY',
      deviceId: this.deviceId
    }).catch(() => {});
  }

  private handleKey(event: KeyEvent): void {
    if (event.type !== KeyType.Down) return;
    const key = event.keyText ? event.keyText.toUpperCase() : '';
    const ctrl = event.getModifierKeyState(['ctrl']);
    if (ctrl && key === 'C') this.reportEvent('COPY', 'copy-blocked');
    if (ctrl && key === 'V') this.reportEvent('PASTE', 'paste-blocked');
    if (ctrl && key === 'X') this.reportEvent('CUT', 'cut-blocked');
    if (key === 'F12' || (ctrl && event.getModifierKeyState(['shift']) && key === 'I')) {
      this.reportEvent('DEVTOOLS_OPEN', 'shortcut-blocked');
    }
  }

  private resolvedType(question: Question): string {
    return QuestionUtil.resolvedType(question);
  }

  private saveStatusText(index: number): string {
    switch (this.saveStatuses[index]) {
      case 'saving': return '保存中';
      case 'saved': return '已保存';
      case 'error': return '保存失败';
      case 'pending': return '待保存';
      default: return '待保存';
    }
  }

  private isAnswered(index: number): boolean {
    const question = this.questions[index];
    if (!question) return false;
    const type = this.resolvedType(question).toUpperCase();
    const raw = this.answerJsons[index] ? this.answerJsons[index] : '';
    const text = this.answerTexts[index] ? this.answerTexts[index] : '';
    if (QuestionUtil.isAdvanced(type)) {
      return (raw.length > 0 && raw !== 'null' && raw !== '[]' && raw !== '{}') || text.length > 0;
    }
    if (QuestionUtil.isEssay(type)) return text.length > 0;
    if (type === 'FILL') {
      const row = this.fillValues[index] ? this.fillValues[index] : [];
      for (let i = 0; i < row.length; i++) {
        if (row[i] && row[i].length > 0) return true;
      }
      return false;
    }
    return this.selectedKeys(index).length > 0;
  }

  private unitAnswered(unit: QuestionUnit): boolean {
    for (let i = 0; i < unit.indexes.length; i++) {
      if (!this.isAnswered(unit.indexes[i])) return false;
    }
    return true;
  }

  private answeredUnits(): number {
    let count = 0;
    for (let i = 0; i < this.units.length; i++) {
      if (this.unitAnswered(this.units[i])) count++;
    }
    return count;
  }

  private savedUnits(): number {
    let count = 0;
    for (let i = 0; i < this.units.length; i++) {
      let saved = true;
      for (let j = 0; j < this.units[i].indexes.length; j++) {
        if (this.saveStatuses[this.units[i].indexes[j]] !== 'saved') saved = false;
      }
      if (saved) count++;
    }
    return count;
  }

  private unitFlagged(unit: QuestionUnit): boolean {
    for (let i = 0; i < unit.indexes.length; i++) {
      if (this.flags[unit.indexes[i]] === true) return true;
    }
    return false;
  }

  private unitScore(unit: QuestionUnit): number {
    let total = 0;
    for (let i = 0; i < unit.indexes.length; i++) {
      const question = this.questions[unit.indexes[i]];
      total += question && question.score ? question.score : 0;
    }
    return total;
  }

  private progressPercent(): number {
    if (this.units.length === 0) return 0;
    return Math.round(this.answeredUnits() / this.units.length * 100);
  }

  private currentUnit(): QuestionUnit | null {
    return this.currentUnitIndex >= 0 && this.currentUnitIndex < this.units.length
      ? this.units[this.currentUnitIndex] : null;
  }

  private unitQuestions(unit: QuestionUnit): Question[] {
    const result: Question[] = [];
    for (let i = 0; i < unit.indexes.length; i++) result.push(this.questions[unit.indexes[i]]);
    return result;
  }

  private unitAnswerJsons(unit: QuestionUnit): string[] {
    const result: string[] = [];
    for (let i = 0; i < unit.indexes.length; i++) result.push(this.answerJsons[unit.indexes[i]]);
    return result;
  }

  private unitAnswerTexts(unit: QuestionUnit): string[] {
    const result: string[] = [];
    for (let i = 0; i < unit.indexes.length; i++) result.push(this.answerTexts[unit.indexes[i]]);
    return result;
  }

  private unitSaveStatuses(unit: QuestionUnit): string[] {
    const result: string[] = [];
    for (let i = 0; i < unit.indexes.length; i++) result.push(this.saveStatuses[unit.indexes[i]]);
    return result;
  }

  private leave(): void {
    promptAction.showToast({ message: '已自动保存，可稍后断线续考' });
    router.replaceUrl({ url: 'pages/Index' });
  }

  private watermarkSlots(): number[] {
    const result: number[] = [];
    for (let i = 0; i < 16; i++) result.push(i);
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
            .onClick(() => { this.leave(); })
          Text(this.attempt.examName ? this.attempt.examName : '在线作答')
            .fontSize(16).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
            .layoutWeight(1).maxLines(1)
          Text(Formatters.countdown(this.remaining))
            .fontSize(15).fontWeight(FontWeight.Bold)
            .fontColor(this.remaining <= 300 ? Tokens.DANGER : Tokens.PRIMARY)
        }
        .width('100%').padding({ left: 14, right: 14, top: 10, bottom: 10 })
        .backgroundColor(Tokens.SURFACE)

        if (this.warningText.length > 0) {
          Text(this.warningText)
            .width('100%').fontSize(13).fontColor(Tokens.WARNING)
            .backgroundColor(Tokens.WARNING_SOFT)
            .padding({ left: 16, right: 16, top: 8, bottom: 8 })
        }

        if (!this.loaded) {
          LoadingView()
        } else if (this.error.length > 0) {
          Column() { ErrorBanner({ message: this.error }) }.margin(16)
        } else {
          Row() {
            Text('第 ' + String(this.currentUnitIndex + 1) + ' / ' + String(this.units.length) + ' 题')
              .fontSize(12).fontColor(Tokens.PRIMARY_DARK)
            Blank()
            Text('已答 ' + String(this.answeredUnits()) + ' · 已保存 ' + String(this.savedUnits()))
              .fontSize(12).fontColor(Tokens.PRIMARY_DARK)
            Blank()
            Text(String(this.currentUnit() ? this.unitScore(this.currentUnit() as QuestionUnit) : 0) + ' 分')
              .fontSize(12).fontColor(Tokens.PRIMARY_DARK)
          }
          .width('100%').padding({ left: 16, right: 16, top: 9, bottom: 9 })
          .backgroundColor(Tokens.PRIMARY_SOFT)

          Row() {
            Row().width(this.progressPercent() + '%').height(3).backgroundColor(Tokens.PRIMARY)
          }
          .width('100%').height(3).backgroundColor(Tokens.BORDER)

          Scroll() {
            Column({ space: 12 }) {
              if (this.currentUnit()) {
                if ((this.currentUnit() as QuestionUnit).group) {
                  CompositeQuestionView({
                    number: this.currentUnitIndex + 1,
                    group: (this.currentUnit() as QuestionUnit).group as QuestionGroupView,
                    questions: this.unitQuestions(this.currentUnit() as QuestionUnit),
                    answerJsons: this.unitAnswerJsons(this.currentUnit() as QuestionUnit),
                    answerTexts: this.unitAnswerTexts(this.currentUnit() as QuestionUnit),
                    saveStatuses: this.unitSaveStatuses(this.currentUnit() as QuestionUnit),
                    onQuestionChanged: (question: Question, answerJson: string, answerText: string) => {
                      this.onQuestionChanged(question, answerJson, answerText);
                    }
                  })
                } else {
                  this.singleQuestion((this.currentUnit() as QuestionUnit).indexes[0])
                }
              } else {
                Text('暂无题目').fontSize(14).fontColor(Tokens.TEXT_SECONDARY).padding(48)
              }
              Row().height(20)
            }.padding(16)
          }.layoutWeight(1)

          Row({ space: 8 }) {
            Button('上一题')
              .height(44).fontSize(13).backgroundColor(Tokens.SURFACE).fontColor(Tokens.PRIMARY)
              .enabled(this.currentUnitIndex > 0)
              .onClick(() => { if (this.currentUnitIndex > 0) this.currentUnitIndex--; })
            Button('答题卡')
              .height(44).fontSize(13).backgroundColor(Tokens.SURFACE).fontColor(Tokens.PRIMARY)
              .onClick(() => { this.showSheet = true; })
            Blank()
            if (this.currentUnitIndex < this.units.length - 1) {
              Button('下一题')
                .height(44).fontSize(13).backgroundColor(Tokens.PRIMARY).fontColor('#FFFFFF')
                .onClick(() => { this.currentUnitIndex++; })
            } else {
              Button('交卷')
                .height(44).fontSize(13).backgroundColor(Tokens.SUCCESS).fontColor('#FFFFFF')
                .enabled(!this.submitting)
                .onClick(() => { this.confirmSubmit(); })
            }
          }
          .width('100%').padding(12).backgroundColor(Tokens.SURFACE)
        }
      }
      .width('100%').height('100%').backgroundColor(Tokens.BACKGROUND)

      if (this.watermarkEnabled && this.loaded) {
        Column() {
          ForEach(this.watermarkSlots(), (slot: number) => {
            Text(this.watermarkText)
              .fontSize(13).fontColor(Tokens.PRIMARY)
              .opacity(0.10)
              .margin(10)
          }, (slot: number) => slot.toString())
        }
        .width('100%').height('100%')
        .padding(30)
        .rotate({ angle: -18 })
        .hitTestBehavior(HitTestMode.None)
        .zIndex(2)
      }

      if (this.locked) {
        Column({ space: 12 }) {
          Text('作答已锁定').fontSize(18).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
          Text('检测到异常行为，请在 ' + String(this.lockRemaining) + ' 秒后继续；如有疑问请联系监考老师。')
            .fontSize(14).fontColor(Tokens.TEXT_SECONDARY).textAlign(TextAlign.Center)
        }
        .width('88%')
        .padding(24)
        .backgroundColor(Tokens.SURFACE)
        .borderRadius(16)
        .justifyContent(FlexAlign.Center)
        .zIndex(60)
      }

      if (this.loaded && this.fullscreenRequired && !this.enteredFullscreen) {
        Column({ space: 12 }) {
          Text('请进入全屏继续考试').fontSize(18).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
          Text('考试要求全屏作答，退出全屏会被记录并计入风险。')
            .fontSize(14).fontColor(Tokens.TEXT_SECONDARY).textAlign(TextAlign.Center)
          Button('进入全屏')
            .width('100%').height(46).backgroundColor(Tokens.PRIMARY).fontColor('#FFFFFF')
            .onClick(() => { this.enterFullscreen(); })
        }
        .width('88%')
        .padding(24)
        .backgroundColor(Tokens.SURFACE)
        .borderRadius(16)
        .zIndex(55)
      }

      if (this.showSheet) {
        Column() {
          Blank().onClick(() => { this.showSheet = false; })
          Column({ space: 12 }) {
            Text('答题卡').fontSize(17).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
            Grid() {
              ForEach(this.units, (unit: QuestionUnit, index: number) => {
                GridItem() {
                  Text(String(index + 1))
                    .width('100%').height(42).textAlign(TextAlign.Center)
                    .fontSize(14)
                    .fontWeight(index === this.currentUnitIndex ? FontWeight.Bold : FontWeight.Normal)
                    .fontColor(index === this.currentUnitIndex ? Tokens.PRIMARY : Tokens.TEXT_PRIMARY)
                    .backgroundColor(this.unitAnswered(unit) ? Tokens.PRIMARY_SOFT : Tokens.SURFACE)
                    .border({
                      width: index === this.currentUnitIndex || this.unitFlagged(unit) ? 2 : 1,
                      color: index === this.currentUnitIndex ? Tokens.PRIMARY
                        : (this.unitFlagged(unit) ? Tokens.WARNING : Tokens.BORDER)
                    })
                    .borderRadius(8)
                    .onClick(() => { this.currentUnitIndex = index; this.showSheet = false; })
                }
              }, (unit: QuestionUnit, index: number) => unit.key)
            }
            .columnsTemplate('1fr 1fr 1fr 1fr 1fr')
            .columnsGap(8)
            .rowsGap(8)
            .width('100%')
            .height(Math.min(Math.ceil(this.units.length / 5) * 50, 360))
            Button('交卷').width('100%').height(46).backgroundColor(Tokens.SUCCESS).fontColor('#FFFFFF')
              .onClick(() => { this.showSheet = false; this.confirmSubmit(); })
          }
          .width('100%').padding(16)
          .backgroundColor(Tokens.SURFACE)
          .borderRadius({ topLeft: 20, topRight: 20 })
        }
        .width('100%').height('100%').backgroundColor('#66000000')
      }
    }
    .width('100%').height('100%')
    .alignContent(Alignment.Center)
    .focusable(true)
    .onKeyEvent((event: KeyEvent) => { this.handleKey(event); })
  }

  @Builder
  singleQuestion(index: number) {
    CardContainer() {
      Column({ space: 12 }) {
        Row({ space: 8 }) {
          Text('第 ' + String(index + 1) + ' 题').fontSize(15).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
          TagPill({
            label: QuestionUtil.typeText(this.resolvedType(this.questions[index])),
            fg: Tokens.typeColor(this.resolvedType(this.questions[index])).fg,
            bg: Tokens.typeColor(this.resolvedType(this.questions[index])).bg
          })
          Blank()
          Text(this.saveStatusText(index)).fontSize(11).fontColor(Tokens.TEXT_TERTIARY)
          Text('标记')
            .fontSize(12)
            .fontColor(this.flags[index] ? Tokens.WARNING : Tokens.TEXT_SECONDARY)
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .backgroundColor(this.flags[index] ? Tokens.WARNING_SOFT : Tokens.SURFACE_ALT)
            .borderRadius(14)
            .onClick(() => { this.toggleFlag(index); })
        }.width('100%')

        RichContent({ content: this.questions[index].stem ? this.questions[index].stem : '', fontSize: 16 })

        if (QuestionUtil.isAdvanced(this.resolvedType(this.questions[index]))) {
          QuestionInteraction({
            question: this.questions[index],
            answerJson: this.answerJsons[index],
            answerText: this.answerTexts[index],
            onChanged: (answerJson: string, answerText: string) => {
              this.onQuestionChanged(this.questions[index], answerJson, answerText);
            }
          })
        } else if (QuestionUtil.isChoice(this.resolvedType(this.questions[index]))) {
          Column({ space: 10 }) {
            ForEach(this.questions[index].options ? this.questions[index].options : [], (option: ExamOption) => {
              Row({ space: 10 }) {
                Text(option.key ? option.key : '')
                  .fontSize(12).fontWeight(FontWeight.Bold)
                  .fontColor(this.isSelected(index, option.key ? option.key : '') ? '#FFFFFF' : Tokens.TEXT_PRIMARY)
                  .width(24).height(24).textAlign(TextAlign.Center)
                  .backgroundColor(this.isSelected(index, option.key ? option.key : '') ? Tokens.PRIMARY : Tokens.SURFACE_ALT)
                  .borderRadius(12)
                Text(htmlToText(option.text ? option.text : option.content))
                  .fontSize(15).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
              }
              .width('100%').padding(12)
              .backgroundColor(this.isSelected(index, option.key ? option.key : '') ? Tokens.PRIMARY_SOFT : Tokens.SURFACE)
              .borderRadius(8)
              .border({
                width: 1,
                color: this.isSelected(index, option.key ? option.key : '') ? Tokens.PRIMARY : Tokens.BORDER
              })
              .onClick(() => { this.choose(index, this.questions[index], option.key ? option.key : ''); })
            }, (option: ExamOption, i: number) => i.toString())
          }.width('100%')
        } else if ((this.questions[index].type ? this.questions[index].type : '').toUpperCase() === 'FILL') {
          Column({ space: 8 }) {
            ForEach(this.fillValues[index], (value: string, blank: number) => {
              TextInput({ placeholder: '第' + String(blank + 1) + '空', text: value })
                .width('100%').height(44).backgroundColor(Tokens.SURFACE_ALT).borderRadius(8)
                .onChange((v: string) => { this.updateFill(index, blank, v); })
            }, (value: string, blank: number) => blank.toString())
          }.width('100%')
        } else {
          TextArea({ placeholder: '请输入作答内容', text: this.answerTexts[index] })
            .width('100%').height(150).backgroundColor(Tokens.SURFACE_ALT).borderRadius(8)
            .onChange((v: string) => { this.updateEssay(index, v); })
        }
      }.alignItems(HorizontalAlign.Start).width('100%')
    }
  }
}
