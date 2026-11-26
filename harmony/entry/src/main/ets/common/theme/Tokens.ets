export interface ColorPair {
  fg: string;
  bg: string;
}

/** 与 shared/design/tokens.json 一一对应。 */
export class Tokens {
  static readonly PRIMARY: string = '#7BB661';
  static readonly PRIMARY_DEEP: string = '#4F7A33';
  static readonly PRIMARY_DARK: string = '#62963F';
  static readonly PRIMARY_LIGHT: string = '#9CCB84';
  static readonly PRIMARY_SOFT: string = '#E2EFD8';
  static readonly BACKGROUND: string = '#F5F4EB';
  static readonly SURFACE: string = '#FFFDF6';
  static readonly SURFACE_ALT: string = '#FBF7E8';
  static readonly TEXT_PRIMARY: string = '#23271F';
  static readonly TEXT_SECONDARY: string = '#8B9180';
  static readonly TEXT_TERTIARY: string = '#AEB4A4';
  static readonly BORDER: string = '#E8E7DC';
  static readonly BORDER_SOFT: string = '#A6E8E7DC';
  static readonly BORDER_STRONG: string = '#C7DFB4';
  static readonly SUCCESS: string = '#62963F';
  static readonly SUCCESS_SOFT: string = '#E2EFD8';
  static readonly WARNING: string = '#A87417';
  static readonly WARNING_SOFT: string = '#FBF0D5';
  static readonly DANGER: string = '#C65F4A';
  static readonly DANGER_SOFT: string = '#F9E7E1';
  static readonly INFO: string = '#6D28D9';
  static readonly INFO_SOFT: string = '#F5F3FF';
  static readonly PINK: string = '#C77D5A';
  static readonly PINK_SOFT: string = '#F8EDE4';
  static readonly OVERLAY: string = '#66000000';
  static readonly WHITE: string = '#FFFFFF';

  static readonly ACCENT: string = '#F0B23E';
  static readonly ACCENT_SOFT: string = '#FBF0D5';
  static readonly CORAL: string = '#C65F4A';
  static readonly CORAL_SOFT: string = '#F9E7E1';
  static readonly VIOLET: string = '#7C5CFC';
  static readonly VIOLET_SOFT: string = '#F0EDFF';
  static readonly AMBER: string = '#E9A23B';
  static readonly AMBER_SOFT: string = '#FBF0D5';
  static readonly SKY: string = '#6B9F8E';
  static readonly SKY_SOFT: string = '#E9F3EE';
  static readonly SLATE: string = '#7B806F';
  static readonly SLATE_SOFT: string = '#F1F1E8';
  static readonly ROSE: string = '#C77D5A';
  static readonly ROSE_SOFT: string = '#F8EDE4';
  static readonly HERO_END: string = '#FBF7E8';
  static readonly ON_PRIMARY: string = '#161A14';
  static readonly PRIMARY_LINE: string = '#C7DFB4';
  static readonly CREAM: string = '#FBF7E8';

  // 渐变色（供 ArkUI linearGradient 逐段拼装）
  static readonly GRADIENT_PRIMARY: string[] = ['#7BB661', '#8FC57A', '#7BB661'];
  static readonly GRADIENT_HERO: string[] = ['#E2EFD8', '#FBF7E8'];
  static readonly GRADIENT_ACCENT: string[] = ['#7BB661', '#F0B23E'];
  static readonly GRADIENT_SUCCESS: string[] = ['#62963F', '#8FC57A'];
  static readonly GRADIENT_DANGER: string[] = ['#C65F4A', '#E59A83'];
  static readonly GRADIENT_GOLD: string[] = ['#A87417', '#E9A23B'];

  // 圆角
  static readonly RADIUS_SM: number = 14;
  static readonly RADIUS_MD: number = 16;
  static readonly RADIUS_LG: number = 20;
  static readonly RADIUS_XL: number = 24;
  static readonly RADIUS_XXL: number = 22;
  static readonly RADIUS_PILL: number = 999;

  // 阴影
  static readonly SHADOW_CARD_COLOR: string = '#1423271F';
  static readonly SHADOW_CARD_RADIUS: number = 16;
  static readonly SHADOW_CARD_OFFSET_Y: number = 6;
  static readonly SHADOW_HERO_COLOR: string = '#147BB661';
  static readonly SHADOW_HERO_RADIUS: number = 22;
  static readonly SHADOW_HERO_OFFSET_Y: number = 10;
  static readonly SHADOW_BUTTON_COLOR: string = '#1F7BB661';
  static readonly SHADOW_BUTTON_RADIUS: number = 14;
  static readonly SHADOW_BUTTON_OFFSET_Y: number = 8;

  static readonly ICON_PALETTE: ColorPair[] = [
    { fg: '#62963F', bg: '#E2EFD8' },
    { fg: '#4F7A33', bg: '#EEF5E6' },
    { fg: '#A87417', bg: '#FBF0D5' },
    { fg: '#C65F4A', bg: '#F9E7E1' },
    { fg: '#7B806F', bg: '#F1F1E8' },
    { fg: '#6B9F8E', bg: '#E9F3EE' },
    { fg: '#B07A2A', bg: '#F8EFDF' },
    { fg: '#5E7A4A', bg: '#EDF3E6' }
  ];

  static palette(index: number): ColorPair {
    const total = Tokens.ICON_PALETTE.length;
    const safe = index >= 0 ? index % total : 0;
    return Tokens.ICON_PALETTE[safe];
  }

  static typeColor(type?: string): ColorPair {
    switch ((type ? type : '').toUpperCase()) {
      case 'MULTIPLE': return { fg: '#6D28D9', bg: '#F5F3FF' };
      case 'JUDGE': return { fg: '#62963F', bg: '#E2EFD8' };
      case 'FILL': return { fg: '#A87417', bg: '#FBF0D5' };
      case 'ESSAY': return { fg: '#C65F4A', bg: '#F9E7E1' };
      default: return { fg: '#62963F', bg: '#E2EFD8' };
    }
  }
}
