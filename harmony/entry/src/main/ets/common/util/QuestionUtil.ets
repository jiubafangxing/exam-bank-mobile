import { InteractionChoice, InteractionData, InteractionItem, Question } from '../model/Models';

export class QuestionUtil {
  private static readonly TYPE_TEXT: string[] = [
    'SINGLE|单选题', 'MULTIPLE|多选题', 'JUDGE|判断题', 'FILL|填空题', 'ESSAY|问答题',
    'TRANSLATION|翻译题', 'ORDER|排序题', 'MATCH|匹配题', 'ASSOCIATE|关联题',
    'GAP_MATCH|拖拽填空题', 'INLINE_CHOICE|文内选择题', 'HOT_TEXT|文中选词',
    'HOT_SPOT|图片热区题', 'GRAPHIC_ORDER|图片排序题', 'GRAPHIC_ASSOCIATE|图片关联题',
    'GRAPHIC_GAP_MATCH|图片拖拽填空题', 'SELECT_POINT|图片选点题', 'POSITION_OBJECT|对象定位题',
    'SLIDER|滑块数值题', 'UPLOAD|文件上传题', 'DRAWING|绘图题', 'MEDIA|音视频题',
    'CUSTOM|自定义交互题', 'PCI|可移植自定义题'
  ];

  static typeText(code?: string): string {
    const value = (code ? code : '').toUpperCase();
    for (let i = 0; i < QuestionUtil.TYPE_TEXT.length; i++) {
      const parts = QuestionUtil.TYPE_TEXT[i].split('|');
      if (parts[0] === value) return parts[1];
    }
    return code ? code : '题目';
  }

  static resolvedType(question: Question): string {
    if (question.interactionType && question.interactionType.length > 0) return question.interactionType;
    if (question.type && question.type.length > 0) return question.type;
    return question.typeCode ? question.typeCode : '';
  }

  static isChoice(code?: string): boolean {
    const value = (code ? code : '').toUpperCase();
    return value === 'SINGLE' || value === 'MULTIPLE' || value === 'JUDGE';
  }

  static isEssay(code?: string): boolean {
    const value = (code ? code : '').toUpperCase();
    return value === 'ESSAY' || value === 'TRANSLATION';
  }

  static isAdvanced(code?: string): boolean {
    const value = (code ? code : '').toUpperCase();
    return value.length > 0 && !QuestionUtil.isChoice(value) && !QuestionUtil.isEssay(value)
      && value !== 'FILL';
  }

  private static toItems(list?: InteractionChoice[]): InteractionItem[] {
    const result: InteractionItem[] = [];
    if (!list) return result;
    for (let i = 0; i < list.length; i++) {
      const item = list[i];
      if (item && item.key !== undefined && item.key !== null && item.key.length > 0) {
        result.push({ key: item.key, content: item.content ? item.content : '' });
      }
    }
    return result;
  }

  static interactionItems(interaction?: InteractionData): InteractionItem[] {
    if (!interaction) return [];
    let result: InteractionItem[] = [];
    if (interaction.sets && interaction.sets.length > 0) {
      const left = interaction.sets.length > 0 && interaction.sets[0].choices
        ? QuestionUtil.toItems(interaction.sets[0].choices) : [];
      const right = interaction.sets.length > 1 && interaction.sets[1].choices
        ? QuestionUtil.toItems(interaction.sets[1].choices) : [];
      return left.concat(right);
    }
    result = result.concat(QuestionUtil.toItems(interaction.items));
    result = result.concat(QuestionUtil.toItems(interaction.choices));
    const gaps: InteractionChoice[] = [];
    if (interaction.gaps) {
      for (let i = 0; i < interaction.gaps.length; i++) {
        const gap = interaction.gaps[i];
        if (gap) gaps.push({ key: gap.key, content: gap.content });
      }
    }
    result = result.concat(QuestionUtil.toItems(gaps));
    result = result.concat(QuestionUtil.toItems(interaction.gapChoices));
    result = result.concat(QuestionUtil.toItems(interaction.inlineChoices));
    result = result.concat(QuestionUtil.toItems(interaction.hotspots));
    result = result.concat(QuestionUtil.toItems(interaction.hottexts));
    return result;
  }

  static contentOf(interaction: InteractionData | undefined, key: string): string {
    const items = QuestionUtil.interactionItems(interaction);
    for (let i = 0; i < items.length; i++) {
      if (items[i].key === key) return items[i].content;
    }
    return '';
  }

  static formatInteractionAnswer(interaction: InteractionData | undefined, raw?: string): string {
    if (!raw || raw.length === 0) return '';
    let parsed: Object;
    try {
      parsed = JSON.parse(raw) as Object;
    } catch (e) {
      return raw;
    }
    if (Array.isArray(parsed)) {
      const list = parsed as Object[];
      const parts: string[] = [];
      for (let i = 0; i < list.length; i++) {
        const item = list[i];
        if (Array.isArray(item)) {
          const pair = item as Object[];
          const labels: string[] = [];
          for (let j = 0; j < pair.length; j++) {
            const key = String(pair[j]);
            const content = QuestionUtil.contentOf(interaction, key);
            labels.push(content.length > 0 ? content : key);
          }
          parts.push(labels.join(' → '));
        } else {
          const key = String(item);
          const content = QuestionUtil.contentOf(interaction, key);
          parts.push(content.length > 0 ? content : key);
        }
      }
      return parts.join('；');
    }
    const pairs: string[] = [];
    const re = new RegExp('"([^"]+)"\\s*:\\s*("([^"]*)"|[^,}]+)', 'g');
    let matched: RegExpExecArray | null = re.exec(raw);
    while (matched !== null) {
      const key = matched[1];
      const value = matched[3] !== undefined ? matched[3] : matched[2];
      const keyText = QuestionUtil.contentOf(interaction, key);
      const valueText = QuestionUtil.contentOf(interaction, value);
      pairs.push((keyText.length > 0 ? keyText : key) + ' → ' + (valueText.length > 0 ? valueText : value));
      matched = re.exec(raw);
    }
    if (pairs.length > 0) return pairs.join('；');
    return raw;
  }
}
