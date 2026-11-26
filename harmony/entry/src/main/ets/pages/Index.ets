import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import common from '@ohos.app.ability.common';
import { repo } from '../common/repo/CandidateRepository';
import { SessionStore } from '../common/storage/SessionStore';
import {
  ExamSummary, OpenExamSummary, PracticeSet, HomeComponent, HomeItem, User, TabRouteParams
} from '../common/model/Models';
import { Tokens } from '../common/theme/Tokens';
import { AppConfig } from '../common/config/AppConfig';
import { Formatters } from '../common/util/Formatters';
import {
  CardContainer, TagPill, EmptyView, LoadingView, ErrorBanner,
  GradientHero, IconTile, SectionHeader, ListRow, DividerLine, SmallAction
} from '../components/Common';
import { ClassList } from '../components/ClassList';

interface QuickLink {
  label: string;
  tab: number;
  path: string;
}

@Entry
@Component
struct Index {
  @State activeTab: number = 0;

  aboutToAppear(): void {
    const params = router.getParams() as TabRouteParams;
    if (params && params.tab !== undefined && params.tab !== null) {
      const tab = Number(params.tab);
      if (tab >= 0 && tab <= 4) this.activeTab = tab;
    }
  }

  build() {
    Tabs({ barPosition: BarPosition.End, index: this.activeTab }) {
      TabContent() {
        HomeTab({ activeTab: $activeTab })
      }.tabBar(this.tabBar('首', '首页', 0))

      TabContent() {
        ExamsTab({ activeTab: $activeTab })
      }.tabBar(this.tabBar('考', '考试', 1))

      TabContent() {
        PracticeTab()
      }.tabBar(this.tabBar('练', '练习', 2))

      TabContent() {
        ClassList()
      }.tabBar(this.tabBar('班', '班级', 3))

      TabContent() {
        ProfileTab({ activeTab: $activeTab })
      }.tabBar(this.tabBar('我', '我的', 4))
    }
    .onChange((index: number) => {
      this.activeTab = index;
    })
    .barHeight(68)
    .barBackgroundColor(Tokens.SURFACE)
    .backgroundColor(Tokens.BACKGROUND)
  }

  @Builder
  tabBar(glyph: string, title: string, index: number) {
    Column({ space: 2 }) {
      Text(glyph)
        .fontSize(15)
        .fontWeight(this.activeTab === index ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.activeTab === index ? Tokens.PRIMARY_DARK : Tokens.TEXT_SECONDARY)
      Text(title)
        .fontSize(11)
        .fontWeight(this.activeTab === index ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.activeTab === index ? Tokens.PRIMARY_DARK : Tokens.TEXT_SECONDARY)
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }
}

// ============================ 首页 ============================

@Component
struct HomeTab {
  @Link activeTab: number;
  @State components: HomeComponent[] = [];
  @State loading: boolean = true;
  @State error: string = '';
  @State displayName: string = '同学';
  @State dateText: string = '';
  @State bannerIndex: number = 0;
  private bannerTimer: number = -1;

  aboutToAppear(): void {
    this.initHeader();
    this.load();
    this.bannerTimer = setInterval(() => {
      const items = this.bannerItems();
      if (items.length > 1) this.bannerIndex = (this.bannerIndex + 1) % items.length;
    }, 4500);
  }

  aboutToDisappear(): void {
    if (this.bannerTimer >= 0) {
      clearInterval(this.bannerTimer);
      this.bannerTimer = -1;
    }
  }

  private initHeader(): void {
    if (SessionStore.userJson) {
      try {
        const user = JSON.parse(SessionStore.userJson) as User;
        this.displayName = user.realName ? user.realName : (user.username ? user.username : '同学');
      } catch (e) {
        this.displayName = '同学';
      }
    }
    const now = new Date();
    const weekdays: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];
    this.dateText = (now.getMonth() + 1) + '月' + now.getDate() + '日 · ' + weekdays[now.getDay()];
  }

  async load(): Promise<void> {
    try {
      this.components = await repo.home();
      this.error = '';
    } catch (e) {
      this.error = (e as Error).message;
    } finally {
      this.loading = false;
    }
  }

  private itemsOf(component: HomeComponent): HomeItem[] {
    if (component.config && component.config.items) return component.config.items;
    return component.items ? component.items : [];
  }

  private bannerItems(): HomeItem[] {
    for (let i = 0; i < this.components.length; i++) {
      if (this.components[i].componentType === 'BANNER') return this.itemsOf(this.components[i]);
    }
    return [];
  }

  private currentBanner(): HomeItem {
    const items = this.bannerItems();
    if (items.length === 0) return {};
    const index = this.bannerIndex < items.length ? this.bannerIndex : 0;
    return items[index];
  }

  private hasNav(): boolean {
    for (let i = 0; i < this.components.length; i++) {
      if (this.components[i].componentType === 'NAV') return true;
    }
    return false;
  }

  private quickLinks(): QuickLink[] {
    return [
      { label: '我的考试', tab: 1, path: '' },
      { label: '在线练习', tab: 2, path: '' },
      { label: '错题集', tab: -1, path: 'pages/WrongPage' },
      { label: '班级', tab: 3, path: '' },
      { label: '考试组', tab: -1, path: 'pages/ExamGroupPage' },
      { label: '排行榜', tab: -1, path: 'pages/RankingPage' },
      { label: '文章', tab: -1, path: 'pages/ArticleListPage' },
      { label: '教师风采', tab: -1, path: 'pages/TeacherPage' }
    ];
  }

  private goQuick(item: QuickLink): void {
    if (item.tab >= 0) {
      this.activeTab = item.tab;
    } else if (item.path.length > 0) {
      router.pushUrl({ url: item.path });
    }
  }

  private itemLabel(item: HomeItem): string {
    return item.title ? item.title : (item.name ? item.name : (item.label ? item.label : '入口'));
  }

  private itemDesc(item: HomeItem): string {
    return item.summary ? item.summary : (item.intro ? item.intro : (item.description ? item.description : ''));
  }

  private itemTime(item: HomeItem): string {
    const value = item.publishAt ? item.publishAt : (item.createdAt ? item.createdAt : '');
    return value.replace('T', ' ').substring(0, 16);
  }

  private examStatus(status?: string): string {
    switch ((status ? status : '').toUpperCase()) {
      case 'IN_PROGRESS': return '进行中';
      case 'SUBMITTED': return '已交卷';
      case 'GRADED': return '已出分';
      case 'ASSIGNED': return '待参加';
      default: return '待参加';
    }
  }

  private formatEpoch(value?: string): string {
    if (!value) return '时间待定';
    const ms = Number(value);
    if (isNaN(ms) || ms <= 0) return '时间待定';
    const date = new Date(ms);
    return (date.getMonth() + 1) + '月' + date.getDate() + '日 '
      + (date.getHours() < 10 ? '0' : '') + date.getHours() + ':'
      + (date.getMinutes() < 10 ? '0' : '') + date.getMinutes();
  }

  private durationText(seconds?: number): string {
    return seconds && seconds > 0 ? Math.round(seconds / 60) + ' 分钟' : '时长待定';
  }

  private openExternal(url: string): void {
    if (url.length === 0) return;
    const context = getContext(this) as common.UIAbilityContext;
    context.startAbility({ action: 'ohos.want.action.viewData', uri: url }).catch(() => {});
  }

  private openLink(item: HomeItem): void {
    if (item.path && item.path.length > 0) {
      this.openPath(item.path);
    } else if (item.url && item.url.length > 0) {
      this.openExternal(item.url);
    }
  }

  private openPath(path: string): void {
    const value = path.toLowerCase();
    if (value.indexOf('http') === 0) {
      this.openExternal(path);
    } else if (value.indexOf('exam') >= 0) {
      this.activeTab = 1;
    } else if (value.indexOf('practice') >= 0) {
      this.activeTab = 2;
    } else if (value.indexOf('class') >= 0) {
      this.activeTab = 3;
    } else if (value.indexOf('teacher') >= 0) {
      router.pushUrl({ url: 'pages/TeacherPage' });
    } else if (value.indexOf('article') >= 0) {
      router.pushUrl({ url: 'pages/ArticleListPage' });
    } else if (value.indexOf('notification') >= 0) {
      router.pushUrl({ url: 'pages/NotificationPage' });
    } else if (value.indexOf('score') >= 0) {
      router.pushUrl({ url: 'pages/ScorePage' });
    } else if (value.indexOf('wrong') >= 0) {
      router.pushUrl({ url: 'pages/WrongPage' });
    } else if (value.indexOf('member') >= 0) {
      router.pushUrl({ url: 'pages/MemberPage' });
    } else if (value.indexOf('appeal') >= 0) {
      router.pushUrl({ url: 'pages/AppealPage' });
    } else if (value.indexOf('calendar') >= 0) {
      router.pushUrl({ url: 'pages/CalendarPage' });
    } else if (value.indexOf('analysis') >= 0) {
      router.pushUrl({ url: 'pages/AnalysisPage' });
    } else if (value.indexOf('device') >= 0) {
      router.pushUrl({ url: 'pages/DevicePage' });
    }
  }

  private openItem(type: string, item: HomeItem): void {
    if (type === 'ARTICLE') {
      if (item.id) router.pushUrl({ url: 'pages/ArticleDetailPage', params: { articleId: item.id } });
      else router.pushUrl({ url: 'pages/ArticleListPage' });
    } else if (type === 'HOT_EXAM') {
      this.activeTab = 1;
    } else if (type === 'CLASS_RECOMMEND') {
      this.activeTab = 3;
    } else if (type === 'TEACHER') {
      router.pushUrl({ url: 'pages/TeacherPage' });
    } else if (type === 'NOTICE') {
      const link = item.linkUrl ? item.linkUrl : '';
      if (link.length > 0 && link.toLowerCase().indexOf('http') === 0) {
        this.openExternal(link);
      } else if (link.length > 0) {
        this.openPath(link);
      } else {
        router.pushUrl({ url: 'pages/NotificationPage' });
      }
    }
  }

  private sectionMore(type: string): void {
    if (type === 'TEACHER') {
      router.pushUrl({ url: 'pages/TeacherPage' });
    } else if (type === 'CLASS_RECOMMEND') {
      this.activeTab = 3;
    } else if (type === 'HOT_EXAM') {
      this.activeTab = 1;
    } else if (type === 'NOTICE') {
      router.pushUrl({ url: 'pages/NotificationPage' });
    } else {
      router.pushUrl({ url: 'pages/ArticleListPage' });
    }
  }

  private openRegistration(): void {
    if (AppConfig.REGISTRATION_URL.length === 0) {
      promptAction.showToast({ message: '报名入口未配置' });
      return;
    }
    const base = AppConfig.REGISTRATION_URL.endsWith('/')
      ? AppConfig.REGISTRATION_URL.slice(0, AppConfig.REGISTRATION_URL.length - 1)
      : AppConfig.REGISTRATION_URL;
    this.openExternal(base + '/campaigns');
  }

  private palette(index: number): string[] {
    const pair = Tokens.palette(index);
    return [pair.fg, pair.bg];
  }

  build() {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Text('首页').fontSize(22).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
          Blank()
          SmallAction({ label: '我的考试', onTap: () => { this.activeTab = 1; } })
        }.width('100%').padding({ top: 8 })

        GradientHero({ gradientStart: Tokens.PRIMARY_SOFT, gradientEnd: Tokens.CREAM }) {
          Column({ space: 10 }) {
            Row() {
              Text(this.dateText).fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
              Blank()
              Text('在线考试平台')
                .fontSize(11).fontColor(Tokens.PRIMARY_DARK).backgroundColor(Tokens.PRIMARY_SOFT)
                .borderRadius(Tokens.RADIUS_PILL).padding({ left: 10, right: 10, top: 4, bottom: 4 })
            }.width('100%')

            Column({ space: 6 }) {
              Text(Formatters.greeting() + '，' + this.displayName)
                .fontSize(24).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
              Text('今天也要稳稳拿下每一道题')
                .fontSize(13).fontColor(Tokens.TEXT_SECONDARY)
            }.alignItems(HorizontalAlign.Start).width('100%')

            Row({ space: 10 }) {
              Text('进入我的考试')
                .fontSize(13).fontWeight(FontWeight.Bold).fontColor(Tokens.ON_PRIMARY)
                .backgroundColor(Tokens.PRIMARY).borderRadius(Tokens.RADIUS_PILL)
                .padding({ left: 18, right: 18, top: 10, bottom: 10 })
                .onClick(() => { this.activeTab = 1; })
              Text('继续练习')
                .fontSize(13).fontWeight(FontWeight.Medium).fontColor(Tokens.PRIMARY_DARK)
                .border({ width: 1, color: Tokens.PRIMARY_LINE }).borderRadius(Tokens.RADIUS_PILL)
                .padding({ left: 18, right: 18, top: 10, bottom: 10 })
                .onClick(() => { this.activeTab = 2; })
            }.width('100%')
          }.width('100%')
        }

        if (this.loading) {
          LoadingView()
        } else if (this.error.length > 0) {
          ErrorBanner({ message: this.error })
        } else {
          ForEach(this.components, (component: HomeComponent, index: number) => {
            this.componentView(component)
          }, (component: HomeComponent, index: number) => (component.id ? component.id : index.toString()))
        }

        if (!this.loading && this.error.length === 0 && !this.hasNav()) {
          SectionHeader({ title: '快捷入口' })
          CardContainer() {
            Column({ space: 2 }) {
              ForEach(this.quickRows(), (row: number) => {
                Row() {
                  ForEach(this.quickRowLinks(row), (item: QuickLink, col: number) => {
                    Column({ space: 7 }) {
                      IconTile({
                        label: item.label,
                        fg: this.palette(row * 4 + col)[0],
                        bg: this.palette(row * 4 + col)[1],
                        tileSize: 44,
                        fontSize: 17
                      })
                      Text(item.label).fontSize(12).fontColor(Tokens.TEXT_PRIMARY).maxLines(1)
                    }
                    .layoutWeight(1)
                    .onClick(() => { this.goQuick(item); })
                  }, (item: QuickLink, col: number) => row.toString() + '-' + col.toString())
                }.width('100%').padding({ top: 6, bottom: 6 })
              }, (row: number) => row.toString())
            }.width('100%')
          }
        }

        if (AppConfig.REGISTRATION_URL.length > 0) {
          CardContainer() {
            Row({ space: 12 }) {
              IconTile({ label: '报', fg: Tokens.AMBER, bg: Tokens.AMBER_SOFT, tileSize: 44 })
              Column({ space: 3 }) {
                Text('考试报名').fontSize(15).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
                Text('查看招录公告、岗位与报名进度').fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
              }.alignItems(HorizontalAlign.Start).layoutWeight(1)
              Text('›').fontSize(20).fontColor(Tokens.TEXT_TERTIARY)
            }.width('100%').onClick(() => this.openRegistration())
          }
        }

        if (!this.loading && this.error.length === 0 && this.components.length === 0) {
          EmptyView({ text: '暂无首页内容' })
        }
        Row().height(8)
      }
      .width('100%')
      .padding({ left: 16, right: 16, bottom: 16 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Tokens.BACKGROUND)
  }

  private quickRows(): number[] {
    return [0, 1];
  }

  private quickRowLinks(row: number): QuickLink[] {
    const all = this.quickLinks();
    return all.slice(row * 4, row * 4 + 4);
  }

  @Builder
  componentView(component: HomeComponent) {
    if (component.componentType === 'BANNER') {
      this.bannerView()
    } else if (component.componentType === 'NAV') {
      this.navView(component)
    } else if (component.componentType === 'NOTICE') {
      this.noticeView(component)
    } else if (component.componentType === 'HOT_EXAM') {
      this.hotExamView(component)
    } else if (component.componentType === 'ARTICLE' || component.componentType === 'TEACHER'
      || component.componentType === 'CLASS_RECOMMEND') {
      this.contentView(component)
    }
  }

  @Builder
  bannerView() {
    if (this.bannerItems().length > 0) {
      Column({ space: 6 }) {
        Stack({ alignContent: Alignment.BottomStart }) {
          if ((this.currentBanner().imageUrl ? this.currentBanner().imageUrl : (this.currentBanner().coverUrl ? this.currentBanner().coverUrl : '')).length > 0) {
            Image(this.currentBanner().imageUrl ? this.currentBanner().imageUrl : (this.currentBanner().coverUrl ? this.currentBanner().coverUrl : ''))
              .width('100%').height('100%').objectFit(ImageFit.Cover)
          }
          Column()
            .width('100%').height('100%')
            .linearGradient({
              angle: 90,
              colors: [['#80081426', 0], ['#22081426', 0.68], ['#00081426', 1]]
            })
          Column({ space: 5 }) {
            Text(this.currentBanner().tag ? this.currentBanner().tag : '推荐')
              .fontSize(10).fontColor('#FFFFFF').backgroundColor('#33FFFFFF')
              .borderRadius(Tokens.RADIUS_PILL).padding({ left: 9, right: 9, top: 3, bottom: 3 })
            Text(this.itemLabel(this.currentBanner())).fontSize(20).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').maxLines(1)
            if (this.itemDesc(this.currentBanner()).length > 0) {
              Text(this.itemDesc(this.currentBanner())).fontSize(12).fontColor('#E6FFFFFF').maxLines(1)
            }
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%').padding(18)
        }
        .width('100%').height(164)
        .borderRadius(18)
        .clip(true)
        .onClick(() => { this.openLink(this.currentBanner()); })

        if (this.bannerItems().length > 1) {
          Row({ space: 5 }) {
            ForEach(this.bannerItems(), (item: HomeItem, index: number) => {
              Row()
                .width(index === this.bannerIndex ? 16 : 6).height(6)
                .borderRadius(3)
                .backgroundColor(index === this.bannerIndex ? Tokens.PRIMARY : Tokens.BORDER_STRONG)
            }, (item: HomeItem, index: number) => index.toString())
          }.width('100%').justifyContent(FlexAlign.Center)
        }
      }.width('100%')
    }
  }

  @Builder
  navView(component: HomeComponent) {
    if (this.itemsOf(component).length > 0) {
      CardContainer() {
        Column({ space: 2 }) {
          ForEach(this.navRows(this.itemsOf(component).length), (row: number) => {
            Row() {
              ForEach(this.itemsOf(component).slice(row * 4, row * 4 + 4), (item: HomeItem, col: number) => {
                Column({ space: 6 }) {
                  IconTile({
                    label: this.itemLabel(item),
                    fg: this.palette(row * 4 + col)[0],
                    bg: this.palette(row * 4 + col)[1],
                    tileSize: 44,
                    fontSize: 17
                  })
                  Text(this.itemLabel(item)).fontSize(12).fontColor(Tokens.TEXT_PRIMARY).maxLines(1)
                }
                .layoutWeight(1)
                .onClick(() => { this.openLink(item); })
              }, (item: HomeItem, col: number) => row.toString() + '-' + col.toString())
            }.width('100%').padding({ top: 7, bottom: 7 })
          }, (row: number) => row.toString())
        }.width('100%')
      }
    }
  }

  private navRows(count: number): number[] {
    const rows: number[] = [];
    for (let i = 0; i < Math.ceil(count / 4); i++) rows.push(i);
    return rows;
  }

  @Builder
  noticeView(component: HomeComponent) {
    if (this.itemsOf(component).length > 0) {
      Row({ space: 10 }) {
        IconTile({ label: '公', fg: Tokens.AMBER, bg: '#FFFFFFFF', tileSize: 34, fontSize: 14 })
        Text(this.itemLabel(this.itemsOf(component)[0]))
          .fontSize(13).fontColor('#7C4A03').layoutWeight(1).maxLines(1)
        Text('查看').fontSize(12).fontColor(Tokens.AMBER)
        Text('›').fontSize(18).fontColor(Tokens.AMBER)
      }
      .width('100%').padding({ left: 14, right: 14, top: 12, bottom: 12 })
      .backgroundColor('#FFFAF0')
      .border({ width: 1, color: '#FDE7C7' })
      .borderRadius(Tokens.RADIUS_LG)
      .onClick(() => { this.openItem('NOTICE', this.itemsOf(component)[0]); })
    }
  }

  @Builder
  hotExamView(component: HomeComponent) {
    if (this.itemsOf(component).length > 0) {
      SectionHeader({
        title: component.title ? component.title : '热门考试',
        actionLabel: '全部考试',
        onAction: () => { this.activeTab = 1; }
      })
      Scroll() {
        Row({ space: 12 }) {
          ForEach(this.itemsOf(component), (item: HomeItem, index: number) => {
            Column({ space: 4 }) {
              Text(this.examStatus(item.attemptStatus))
                .fontSize(10).fontColor(Tokens.PRIMARY).backgroundColor(Tokens.PRIMARY_SOFT)
                .borderRadius(Tokens.RADIUS_PILL).padding({ left: 9, right: 9, top: 3, bottom: 3 })
              Text(this.itemLabel(item)).fontSize(15).fontWeight(FontWeight.Bold)
                .fontColor(Tokens.TEXT_PRIMARY).maxLines(2)
              Text(this.formatEpoch(item.startEpochMillis)).fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
              Text(this.durationText(item.durationSeconds)).fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
            }
            .alignItems(HorizontalAlign.Start)
            .width(220).padding(14)
            .backgroundColor(Tokens.SURFACE).borderRadius(16)
            .border({ width: 1, color: Tokens.BORDER })
            .onClick(() => { this.activeTab = 1; })
          }, (item: HomeItem, index: number) => index.toString())
        }
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')
      .padding({ bottom: 2 })
    }
  }

  @Builder
  contentView(component: HomeComponent) {
    if (this.itemsOf(component).length > 0) {
      SectionHeader({
        title: component.title ? component.title : (component.componentType === 'TEACHER' ? '教师风采'
          : (component.componentType === 'CLASS_RECOMMEND' ? '推荐班级' : '精选内容')),
        actionLabel: '查看更多',
        onAction: () => { this.sectionMore(component.componentType ? component.componentType : ''); }
      })
      CardContainer() {
        Column() {
          ForEach(this.itemsOf(component), (item: HomeItem, index: number) => {
            Row({ space: 12 }) {
              if ((item.coverUrl ? item.coverUrl : (item.avatarUrl ? item.avatarUrl : '')).length > 0) {
                Image(item.coverUrl ? item.coverUrl : (item.avatarUrl ? item.avatarUrl : ''))
                  .width(64).height(64).borderRadius(12).objectFit(ImageFit.Cover)
              } else {
                IconTile({
                  label: component.componentType === 'TEACHER' ? '师'
                    : (component.componentType === 'CLASS_RECOMMEND' ? '班' : '文'),
                  fg: this.palette(index)[0],
                  bg: this.palette(index)[1],
                  tileSize: 56,
                  fontSize: 21
                })
              }
              Column({ space: 3 }) {
                Text(this.itemLabel(item)).fontSize(15).fontWeight(FontWeight.Bold)
                  .fontColor(Tokens.TEXT_PRIMARY).maxLines(1)
                if (this.itemDesc(item).length > 0) {
                  Text(this.itemDesc(item)).fontSize(12).fontColor(Tokens.TEXT_SECONDARY).maxLines(2)
                }
                if (this.itemTime(item).length > 0) {
                  Text(this.itemTime(item)).fontSize(11).fontColor(Tokens.TEXT_TERTIARY).maxLines(1)
                }
              }.alignItems(HorizontalAlign.Start).layoutWeight(1)
              Text('›').fontSize(18).fontColor(Tokens.TEXT_TERTIARY)
            }
            .width('100%').padding({ top: 9, bottom: 9 })
            .onClick(() => { this.openItem(component.componentType ? component.componentType : '', item); })
            if (index < this.itemsOf(component).length - 1) {
              DividerLine()
            }
          }, (item: HomeItem, index: number) => index.toString())
        }.width('100%')
      }
    }
  }
}

// ============================ 考试 ============================

@Component
struct ExamsTab {
  @Link activeTab: number;
  @State keyword: string = '';
  @State period: string = '';
  @State paidFilter: string = '';
  @State sort: string = 'startAsc';
  @State exams: ExamSummary[] = [];
  @State openExams: OpenExamSummary[] = [];
  @State loading: boolean = true;
  @State error: string = '';
  @State showPassword: boolean = false;
  @State passwordValue: string = '';
  @State pendingExamId: string = '';
  @State pendingExamName: string = '';
  @State pendingResult: boolean = false;

  aboutToAppear(): void {
    this.load();
  }

  async load(): Promise<void> {
    this.loading = true;
    try {
      const params = new Map<string, string>();
      if (this.keyword.length > 0) params.set('keyword', this.keyword);
      if (this.paidFilter.length > 0) params.set('paid', this.paidFilter);
      if (this.sort.length > 0) params.set('sort', this.sort);
      const list = await repo.exams(params);
      this.exams = this.sortExams(list);
      const assigned: string[] = [];
      for (let i = 0; i < list.length; i++) {
        if (list[i].id) assigned.push(list[i].id);
      }
      const open = await repo.openExams();
      const visible: OpenExamSummary[] = [];
      for (let i = 0; i < open.length; i++) {
        if (open[i] && open[i].id && assigned.indexOf(open[i].id) < 0) visible.push(open[i]);
      }
      this.openExams = this.sortOpen(visible);
      this.error = '';
    } catch (e) {
      this.error = (e as Error).message;
    } finally {
      this.loading = false;
    }
  }

  private timeOf(value?: string): number {
    if (!value) return Number.MAX_SAFE_INTEGER;
    const time = Date.parse(value);
    return isNaN(time) ? Number.MAX_SAFE_INTEGER : time;
  }

  private sortExams(list: ExamSummary[]): ExamSummary[] {
    const result = list.slice();
    if (this.sort === 'name') {
      result.sort((a: ExamSummary, b: ExamSummary) => {
        const left = a.name ? a.name : '';
        const right = b.name ? b.name : '';
        return left < right ? -1 : (left > right ? 1 : 0);
      });
    } else {
      result.sort((a: ExamSummary, b: ExamSummary) => this.timeOf(a.startTime) - this.timeOf(b.startTime));
    }
    return result;
  }

  private sortOpen(list: OpenExamSummary[]): OpenExamSummary[] {
    const result = list.slice();
    result.sort((a: OpenExamSummary, b: OpenExamSummary) => this.timeOf(a.startTime) - this.timeOf(b.startTime));
    return result;
  }

  private matchPeriod(start?: string, end?: string): boolean {
    if (this.period.length === 0) return true;
    const now = Date.now();
    const startAt = start ? Date.parse(start) : NaN;
    const endAt = end ? Date.parse(end) : NaN;
    if (this.period === 'UPCOMING') return !isNaN(startAt) && startAt > now;
    if (this.period === 'ONGOING') {
      return (isNaN(startAt) || startAt <= now) && (isNaN(endAt) || endAt >= now);
    }
    if (this.period === 'ENDED') return !isNaN(endAt) && endAt < now;
    return true;
  }

  private filteredExams(): ExamSummary[] {
    return this.exams.filter((exam: ExamSummary) => this.matchPeriod(exam.startTime, exam.endTime));
  }

  private filteredOpen(): OpenExamSummary[] {
    return this.openExams.filter((exam: OpenExamSummary) => this.matchPeriod(exam.startTime, exam.endTime));
  }

  private statusLabel(status?: string): string {
    const value = (status ? status : '').toUpperCase();
    switch (value) {
      case 'ASSIGNED': return '待开始';
      case 'IN_PROGRESS':
      case 'STARTED': return '作答中';
      case 'SUBMITTED': return '已交卷';
      case 'GRADING': return '阅卷中';
      case 'GRADED': return '已出分';
      case 'ABSENT': return '缺考';
      case 'EXPIRED': return '已过期';
      case 'REGISTERED': return '待审核/缴费';
      case 'ELIGIBLE': return '具备资格';
      case 'REJECTED': return '未通过';
      case 'CANCELLED': return '已取消';
      default: return status ? status : '';
    }
  }

  private statusFg(status?: string): string {
    const value = (status ? status : '').toUpperCase();
    if (value === 'IN_PROGRESS' || value === 'STARTED') return Tokens.PRIMARY;
    if (value === 'GRADED') return Tokens.SUCCESS;
    if (value === 'SUBMITTED' || value === 'GRADING') return Tokens.WARNING;
    if (value === 'ABSENT' || value === 'REJECTED') return Tokens.DANGER;
    return Tokens.TEXT_SECONDARY;
  }

  private statusBg(status?: string): string {
    const value = (status ? status : '').toUpperCase();
    if (value === 'IN_PROGRESS' || value === 'STARTED') return Tokens.PRIMARY_SOFT;
    if (value === 'GRADED') return Tokens.SUCCESS_SOFT;
    if (value === 'SUBMITTED' || value === 'GRADING') return Tokens.WARNING_SOFT;
    if (value === 'ABSENT' || value === 'REJECTED') return Tokens.DANGER_SOFT;
    return Tokens.SURFACE_ALT;
  }

  private canStart(status?: string): boolean {
    const value = (status ? status : '').toUpperCase();
    return ['SUBMITTED', 'GRADED', 'REGISTERED', 'REJECTED', 'CANCELLED'].indexOf(value) < 0;
  }

  private accessModeText(mode?: string): string {
    switch ((mode ? mode : '').toUpperCase()) {
      case 'PAID': return '付费考试';
      case 'PASSWORD': return '密码考试';
      case 'VIP': return 'VIP 考试';
      case 'POINTS': return '积分考试';
      case 'QRCODE': return '扫码考试';
      case 'ORG_POSITION': return '部门考试';
      case 'REGISTER': return '报名考试';
      case 'APPROVAL': return '申报审核';
      case 'CLASS': return '班级考试';
      case 'FIXED': return '固定人群';
      default: return mode ? mode : '开放考试';
    }
  }

  private conditionText(exam: OpenExamSummary): string {
    if (exam.accessMode === 'REGISTER') return '请先报名';
    if (exam.accessMode === 'APPROVAL') return '审核中';
    return this.accessModeText(exam.accessMode);
  }

  private openRegistration(): void {
    if (AppConfig.REGISTRATION_URL.length === 0) {
      promptAction.showToast({ message: '报名入口未配置' });
      return;
    }
    const base = AppConfig.REGISTRATION_URL.endsWith('/')
      ? AppConfig.REGISTRATION_URL.slice(0, AppConfig.REGISTRATION_URL.length - 1)
      : AppConfig.REGISTRATION_URL;
    const context = getContext(this) as common.UIAbilityContext;
    context.startAbility({ action: 'ohos.want.action.viewData', uri: base + '/campaigns' }).catch(() => {});
  }

  private async launchExam(examId: string, examName: string, result: boolean, password?: string): Promise<void> {
    try {
      const state = await repo.startExam(examId, password);
      if (result || state.status === 'SUBMITTED' || state.status === 'GRADED') {
        router.pushUrl({ url: 'pages/ResultPage', params: { attemptId: state.attemptId } });
      } else {
        router.pushUrl({ url: 'pages/ExamTakingPage', params: { examId: examId } });
      }
    } catch (e) {
      const message = (e as Error).message;
      if (!password && message.indexOf('密码') >= 0) {
        this.pendingExamId = examId;
        this.pendingExamName = examName;
        this.pendingResult = result;
        this.passwordValue = '';
        this.showPassword = true;
      } else {
        promptAction.showToast({ message: message });
      }
    }
  }

  private confirmPassword(): void {
    if (this.passwordValue.length === 0) {
      promptAction.showToast({ message: '请输入考试密码' });
      return;
    }
    const id = this.pendingExamId;
    const name = this.pendingExamName;
    const asResult = this.pendingResult;
    this.showPassword = false;
    this.launchExam(id, name, asResult, this.passwordValue);
  }

  private async startOpen(exam: OpenExamSummary): Promise<void> {
    const id = exam.id ? exam.id : '';
    const name = exam.name ? exam.name : '';
    if (exam.eligibility === 'NEED_PAYMENT') {
      try {
        await repo.payOpenExam(id);
        promptAction.showToast({ message: '缴费成功，已加入考试' });
        await this.load();
        await this.launchExam(id, name, false);
      } catch (e) {
        promptAction.showToast({ message: (e as Error).message });
      }
      return;
    }
    if (exam.eligibility === 'READY_TO_START') {
      await this.launchExam(id, name, false);
      return;
    }
    if (exam.accessMode === 'REGISTER' || exam.accessMode === 'APPROVAL') {
      this.openRegistration();
      return;
    }
    promptAction.showToast({ message: this.conditionText(exam) });
  }

  private logout(): void {
    repo.logout().catch(() => {}).then(() => {
      SessionStore.clear().then(() => {
        router.replaceUrl({ url: 'pages/LoginPage' });
      });
    });
  }

  build() {
    Stack() {
      Column() {
        Row() {
          SmallAction({ label: '首页', onTap: () => { this.activeTab = 0; } })
          Blank()
          Text('我的考试').fontSize(20).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
          Blank()
          SmallAction({ label: '退出', color: Tokens.DANGER, bg: Tokens.DANGER_SOFT, onTap: () => { this.logout(); } })
        }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 8 })

        Scroll() {
          Column({ space: 12 }) {
            GradientHero({ gradientStart: Tokens.PRIMARY, gradientEnd: Tokens.HERO_END }) {
              Column({ space: 6 }) {
                Text(Formatters.greeting() + '，' + this.displayName())
                  .fontSize(21).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
                Text('欢迎回来，请按考试时间参加；支持断线续考，作答会自动保存。')
                  .fontSize(13).fontColor('#E0FFFFFF')
              }.alignItems(HorizontalAlign.Start).width('100%')
            }

            CardContainer() {
              Column({ space: 10 }) {
                Row({ space: 8 }) {
                  TextInput({ placeholder: '搜索考试名称', text: this.keyword })
                    .layoutWeight(1).height(44).backgroundColor(Tokens.SURFACE_ALT).borderRadius(10)
                    .onChange((value: string) => { this.keyword = value; })
                    .onSubmit(() => { this.load(); })
                  Button('筛选').height(44).fontSize(13).backgroundColor(Tokens.PRIMARY)
                    .onClick(() => { this.load(); })
                }.width('100%')

                Scroll() {
                  Row({ space: 8 }) {
                    this.chip('全部时间', this.period === '', () => { this.period = ''; })
                    this.chip('未开始', this.period === 'UPCOMING', () => { this.period = 'UPCOMING'; })
                    this.chip('进行中', this.period === 'ONGOING', () => { this.period = 'ONGOING'; })
                    this.chip('已结束', this.period === 'ENDED', () => { this.period = 'ENDED'; })
                  }
                }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).width('100%')

                Scroll() {
                  Row({ space: 8 }) {
                    this.chip('全部', this.paidFilter === '', () => { this.paidFilter = ''; this.load(); })
                    this.chip('免费', this.paidFilter === 'false', () => { this.paidFilter = 'false'; this.load(); })
                    this.chip('付费', this.paidFilter === 'true', () => { this.paidFilter = 'true'; this.load(); })
                    this.chip('时间从早到晚', this.sort === 'startAsc', () => { this.sort = 'startAsc'; this.load(); })
                    this.chip('名称', this.sort === 'name', () => { this.sort = 'name'; this.load(); })
                  }
                }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).width('100%')
              }.width('100%')
            }

            if (this.loading) {
              LoadingView()
            } else if (this.error.length > 0) {
              ErrorBanner({ message: this.error })
            } else if (this.filteredExams().length === 0 && this.filteredOpen().length === 0) {
              EmptyView({ text: '暂无考试' })
            } else {
              ForEach(this.filteredExams(), (exam: ExamSummary, index: number) => {
                this.examCard(exam)
              }, (exam: ExamSummary, index: number) => index.toString())

              if (this.filteredOpen().length > 0) {
                SectionHeader({ title: '开放考试' })
                ForEach(this.filteredOpen(), (exam: OpenExamSummary, index: number) => {
                  this.openExamCard(exam)
                }, (exam: OpenExamSummary, index: number) => index.toString())
              }
            }
            Row().height(20)
          }.width('100%').padding({ left: 16, right: 16, bottom: 16 })
        }.layoutWeight(1)
      }.width('100%').height('100%').backgroundColor(Tokens.BACKGROUND)

      if (this.showPassword) {
        this.passwordOverlay()
      }
    }.width('100%').height('100%')
  }

  private displayName(): string {
    if (SessionStore.userJson) {
      try {
        const user = JSON.parse(SessionStore.userJson) as User;
        return user.realName ? user.realName : (user.username ? user.username : '同学');
      } catch (e) {
        return '同学';
      }
    }
    return '同学';
  }

  @Builder
  chip(label: string, active: boolean, action: () => void) {
    Text(label)
      .fontSize(12).fontColor(active ? '#FFFFFF' : Tokens.TEXT_SECONDARY)
      .backgroundColor(active ? Tokens.PRIMARY : Tokens.SURFACE)
      .borderRadius(Tokens.RADIUS_PILL)
      .padding({ left: 14, right: 14, top: 7, bottom: 7 })
      .onClick(action)
  }

  @Builder
  metaItem(label: string, value: string) {
    Column({ space: 2 }) {
      Text(label).fontSize(10).fontColor(Tokens.TEXT_TERTIARY)
      Text(value).fontSize(12).fontWeight(FontWeight.Medium).fontColor(Tokens.TEXT_SECONDARY).maxLines(1)
    }.alignItems(HorizontalAlign.Start)
  }

  @Builder
  actionButton(label: string, filled: boolean, action: () => void) {
    Text(label)
      .fontSize(13).fontWeight(FontWeight.Medium)
      .fontColor(filled ? '#FFFFFF' : Tokens.PRIMARY)
      .backgroundColor(filled ? Tokens.PRIMARY : Tokens.PRIMARY_SOFT)
      .padding({ left: 16, right: 16, top: 9, bottom: 9 })
      .borderRadius(Tokens.RADIUS_MD)
      .onClick(action)
  }

  @Builder
  examCard(exam: ExamSummary) {
    CardContainer() {
      Column({ space: 6 }) {
        if (exam.coverUrl && exam.coverUrl.length > 0) {
          Image(exam.coverUrl).width('100%').height(130).objectFit(ImageFit.Cover)
            .borderRadius(Tokens.RADIUS_LG).margin({ bottom: 6 })
        }
        Row({ space: 8 }) {
          Column({ space: 2 }) {
            Text(exam.name ? exam.name : '').fontSize(16).fontWeight(FontWeight.Bold)
              .fontColor(Tokens.TEXT_PRIMARY).maxLines(2)
            Row() {
              Text(exam.paperName ? exam.paperName : '未命名试卷').fontSize(13).fontColor(Tokens.TEXT_SECONDARY)
              if (exam.displayPrice !== undefined && exam.displayPrice > 0) {
                Text(' · ¥' + Formatters.scoreText(exam.displayPrice))
                  .fontSize(13).fontColor(Tokens.DANGER)
              }
            }
            if (exam.intro && exam.intro.length > 0) {
              Text(exam.intro).fontSize(12).fontColor(Tokens.TEXT_SECONDARY).maxLines(2)
            }
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          TagPill({
            label: this.statusLabel(exam.attemptStatus),
            fg: this.statusFg(exam.attemptStatus),
            bg: this.statusBg(exam.attemptStatus)
          })
        }.width('100%')

        Row({ space: 14 }) {
          this.metaItem('开始', Formatters.epochToDateTime(exam.startEpochMillis))
          this.metaItem('结束', Formatters.epochToDateTime(exam.endEpochMillis))
          this.metaItem('时长', Formatters.durationText(exam.durationSeconds))
          if (exam.totalScore !== undefined) this.metaItem('总分', Formatters.scoreText(exam.totalScore))
          if (exam.score !== undefined) this.metaItem('成绩', Formatters.scoreText(exam.score))
        }.width('100%').margin({ top: 4 })

        Row({ space: 10 }) {
          if (this.canStart(exam.attemptStatus)) {
            this.actionButton('开始/继续作答', true, () => {
              this.launchExam(exam.id ? exam.id : '', exam.name ? exam.name : '', false);
            })
          }
          if (exam.attemptStatus === 'SUBMITTED' || exam.attemptStatus === 'GRADED') {
            this.actionButton('查看成绩', false, () => {
              this.launchExam(exam.id ? exam.id : '', exam.name ? exam.name : '', true);
            })
          }
        }.width('100%').margin({ top: 6 })
      }.alignItems(HorizontalAlign.Start).width('100%')
    }
  }

  @Builder
  openExamCard(exam: OpenExamSummary) {
    CardContainer() {
      Column({ space: 6 }) {
        Row({ space: 8 }) {
          Column({ space: 4 }) {
            Text(exam.name ? exam.name : '').fontSize(16).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY).maxLines(2)
            Row() {
              Text(this.accessModeText(exam.accessMode)).fontSize(13).fontColor(Tokens.TEXT_SECONDARY)
              if (exam.price !== undefined && exam.price > 0) {
                Text(' / ¥' + Formatters.scoreText(exam.price)).fontSize(13).fontColor(Tokens.DANGER)
              }
            }
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          if (exam.eligibility === 'NEED_PAYMENT') {
            TagPill({ label: '待缴费', fg: Tokens.WARNING, bg: Tokens.WARNING_SOFT })
          } else if (exam.eligibility === 'READY_TO_START') {
            TagPill({ label: '可开始', fg: Tokens.SUCCESS, bg: Tokens.SUCCESS_SOFT })
          } else {
            TagPill({ label: '需条件', fg: Tokens.TEXT_SECONDARY, bg: Tokens.SURFACE_ALT })
          }
        }.width('100%')

        Row({ space: 14 }) {
          this.metaItem('开始', Formatters.epochToDateTime(exam.startEpochMillis))
          this.metaItem('结束', Formatters.epochToDateTime(exam.endEpochMillis))
          this.metaItem('时长', Formatters.durationText(exam.durationSeconds))
          if (exam.totalScore !== undefined) this.metaItem('总分', Formatters.scoreText(exam.totalScore))
        }.width('100%').margin({ top: 4 })

        Row({ space: 10 }) {
          if (exam.accessMode === 'REGISTER' || exam.accessMode === 'APPROVAL') {
            this.actionButton('去报名', false, () => { this.openRegistration(); })
          }
          if (exam.eligibility === 'NEED_PAYMENT') {
            this.actionButton('缴费进入', true, () => { this.startOpen(exam); })
          } else if (exam.eligibility === 'READY_TO_START') {
            this.actionButton('开始作答', true, () => { this.startOpen(exam); })
          } else {
            TagPill({ label: this.conditionText(exam), fg: Tokens.WARNING, bg: Tokens.WARNING_SOFT })
          }
        }.width('100%').margin({ top: 4 })
      }.alignItems(HorizontalAlign.Start).width('100%')
    }
  }

  @Builder
  passwordOverlay() {
    Column() {
      Blank().layoutWeight(1).onClick(() => { this.showPassword = false; })
      Column({ space: 12 }) {
        Text('请输入考试密码').fontSize(17).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
        TextInput({ placeholder: '请输入考试密码', text: this.passwordValue })
          .type(InputType.Password).height(46)
          .backgroundColor(Tokens.SURFACE_ALT).borderRadius(Tokens.RADIUS_MD)
          .onChange((value: string) => { this.passwordValue = value; })
        Row({ space: 12 }) {
          Button('取消')
            .layoutWeight(1).height(44).borderRadius(Tokens.RADIUS_MD)
            .backgroundColor(Tokens.SURFACE_ALT).fontColor(Tokens.TEXT_SECONDARY)
            .onClick(() => { this.showPassword = false; })
          Button('进入考试')
            .layoutWeight(1).height(44).borderRadius(Tokens.RADIUS_MD)
            .fontColor('#FFFFFF').backgroundColor(Tokens.PRIMARY)
            .onClick(() => { this.confirmPassword(); })
        }.width('100%')
      }
      .width('100%').padding(20).backgroundColor(Tokens.SURFACE)
      .borderRadius({ topLeft: Tokens.RADIUS_XL, topRight: Tokens.RADIUS_XL })
    }
    .width('100%').height('100%').backgroundColor(Tokens.OVERLAY).justifyContent(FlexAlign.End)
  }
}

// ============================ 练习 ============================

@Component
struct PracticeTab {
  @State sets: PracticeSet[] = [];
  @State loading: boolean = true;
  @State error: string = '';
  @State keyword: string = '';
  @State showPassword: boolean = false;
  @State passwordValue: string = '';
  @State pendingSet: PracticeSet = {};

  aboutToAppear(): void {
    this.load();
  }

  async load(): Promise<void> {
    try {
      this.sets = await repo.practiceSets();
      this.error = '';
    } catch (e) {
      this.error = (e as Error).message;
    } finally {
      this.loading = false;
    }
  }

  private filteredSets(): PracticeSet[] {
    const key = this.keyword.trim();
    if (key.length === 0) return this.sets;
    return this.sets.filter((item: PracticeSet) => {
      const title = item.title ? item.title : (item.name ? item.name : '');
      return title.indexOf(key) >= 0;
    });
  }

  private modeText(mode?: string): string {
    switch ((mode ? mode : '').toUpperCase()) {
      case 'RANDOM': return '随机抽题';
      case 'SHUFFLE': return '题目乱序';
      default: return '固定题目';
    }
  }

  private accessText(mode?: string): string {
    switch ((mode ? mode : 'NORMAL').toUpperCase()) {
      case 'FIXED': return '指定学员';
      case 'CLASS': return '年级/班级';
      case 'PAID': return '付费练习';
      case 'PASSWORD': return '密码进入';
      case 'VIP': return '会员专享';
      case 'POINTS': return '积分兑换';
      case 'QRCODE': return '扫码进入';
      default: return '普通练习';
    }
  }

  private openSet(set: PracticeSet): void {
    const mode = (set.accessMode ? set.accessMode : 'NORMAL').toUpperCase();
    const reason = set.lockReason ? set.lockReason : '';
    if (set.unlocked === false) {
      if (mode === 'PASSWORD') {
        this.pendingSet = set;
        this.passwordValue = '';
        this.showPassword = true;
        return;
      }
      if (mode === 'PAID' || reason.indexOf('购买') >= 0) {
        promptAction.showToast({ message: reason.length > 0 ? reason : '请先购买该练习' });
        router.pushUrl({ url: 'pages/MemberPage', params: { bizType: 'PRACTICE', bizId: set.id } });
        return;
      }
      if (mode === 'POINTS' || reason.indexOf('积分') >= 0) {
        promptAction.showToast({ message: reason.length > 0 ? reason : '积分不足，请先获取积分' });
        router.pushUrl({ url: 'pages/PointsPage' });
        return;
      }
      if (mode === 'VIP' || reason.indexOf('会员') >= 0) {
        promptAction.showToast({ message: reason.length > 0 ? reason : '该练习需要会员等级' });
        router.pushUrl({ url: 'pages/MemberPage' });
        return;
      }
      if (mode === 'QRCODE') {
        promptAction.showToast({ message: '请扫描老师提供的练习二维码进入' });
        return;
      }
      promptAction.showToast({ message: reason.length > 0 ? reason : '该练习需要先满足进入条件' });
      return;
    }
    if (mode === 'POINTS') {
      AlertDialog.show({
        title: '积分兑换练习',
        message: '本次进入将消耗 ' + String(set.pointsCost ? set.pointsCost : 0) + ' 积分，完成后还可获得练习奖励积分。是否继续？',
        primaryButton: { value: '取消', action: () => {} },
        secondaryButton: { value: '确认进入', action: () => { this.startSet(set); } }
      });
      return;
    }
    this.startSet(set);
  }

  private async startSet(set: PracticeSet, password?: string): Promise<void> {
    try {
      const record = await repo.practiceStart(set.id ? set.id : '', password);
      if (!record.recordId) {
        promptAction.showToast({ message: '未能获取练习记录，请重试' });
        return;
      }
      promptAction.showToast({ message: '已进入练习' });
      router.pushUrl({
        url: 'pages/PracticeTakingPage',
        params: { recordId: record.recordId, setId: record.setId ? record.setId : set.id }
      });
    } catch (e) {
      promptAction.showToast({ message: (e as Error).message });
    }
  }

  private confirmPassword(): void {
    const target = this.pendingSet;
    this.showPassword = false;
    this.startSet(target, this.passwordValue);
  }

  build() {
    Stack() {
      Column() {
        Row() {
          Text('在线练习').fontSize(20).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
          Blank()
          SmallAction({ label: '统计', onTap: () => { router.pushUrl({ url: 'pages/PracticeStatsPage' }); } })
        }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 4 })

        Row() {
          TextInput({ placeholder: '搜索练习名称', text: this.keyword })
            .layoutWeight(1).height(44).backgroundColor(Tokens.SURFACE).borderRadius(Tokens.RADIUS_PILL)
            .padding({ left: 16, right: 16 })
            .onChange((value: string) => { this.keyword = value; })
        }.width('100%').padding({ left: 16, right: 16, top: 6, bottom: 6 })

        if (this.loading) {
          LoadingView()
        } else if (this.error.length > 0) {
          ErrorBanner({ message: this.error })
        } else if (this.filteredSets().length === 0) {
          EmptyView({ text: '暂无练习' })
        } else {
          Scroll() {
            Column({ space: 12 }) {
              ForEach(this.filteredSets(), (set: PracticeSet, index: number) => {
                this.setCard(set)
              }, (set: PracticeSet, index: number) => index.toString())
              Row().height(20)
            }.padding({ left: 16, right: 16, top: 6, bottom: 16 })
          }.layoutWeight(1)
        }
      }.width('100%').height('100%').backgroundColor(Tokens.BACKGROUND)

      if (this.showPassword) {
        Column() {
          Blank().layoutWeight(1).onClick(() => { this.showPassword = false; })
          Column({ space: 12 }) {
            Text('请输入练习密码').fontSize(17).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
            TextInput({ placeholder: '请输入练习密码', text: this.passwordValue })
              .type(InputType.Password).height(46)
              .backgroundColor(Tokens.SURFACE_ALT).borderRadius(Tokens.RADIUS_MD)
              .onChange((value: string) => { this.passwordValue = value; })
            Row({ space: 12 }) {
              Button('取消')
                .layoutWeight(1).height(44).borderRadius(Tokens.RADIUS_MD)
                .backgroundColor(Tokens.SURFACE_ALT).fontColor(Tokens.TEXT_SECONDARY)
                .onClick(() => { this.showPassword = false; })
              Button('进入练习')
                .layoutWeight(1).height(44).borderRadius(Tokens.RADIUS_MD)
                .fontColor('#FFFFFF').backgroundColor(Tokens.ACCENT)
                .onClick(() => { this.confirmPassword(); })
            }.width('100%')
          }
          .width('100%').padding(20).backgroundColor(Tokens.SURFACE)
          .borderRadius({ topLeft: Tokens.RADIUS_XL, topRight: Tokens.RADIUS_XL })
        }
        .width('100%').height('100%').backgroundColor(Tokens.OVERLAY).justifyContent(FlexAlign.End)
      }
    }.width('100%').height('100%')
  }

  @Builder
  setCard(set: PracticeSet) {
    CardContainer() {
      Column({ space: 6 }) {
        Row({ space: 8 }) {
          Text(set.title ? set.title : (set.name ? set.name : ''))
            .fontSize(16).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1).maxLines(2)
          TagPill({
            label: set.unlocked === false ? (set.lockReason ? set.lockReason : '未开放') : '开始练习',
            fg: set.unlocked === false ? Tokens.WARNING : Tokens.SUCCESS,
            bg: set.unlocked === false ? Tokens.WARNING_SOFT : Tokens.SUCCESS_SOFT
          })
        }.width('100%')

        Text(set.description ? set.description : '完成练习即可自动判分并收录错题')
          .fontSize(13).fontColor(Tokens.TEXT_SECONDARY).maxLines(2)

        Flex({ wrap: FlexWrap.Wrap }) {
          TagPill({ label: this.accessText(set.accessMode), fg: Tokens.PRIMARY, bg: Tokens.PRIMARY_SOFT })
          Text(this.modeText(set.mode)).fontSize(12).fontColor(Tokens.TEXT_SECONDARY).margin({ left: 8, right: 8 })
          Text(String(set.questionCount ? set.questionCount : 0) + ' 题').fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
          if (set.durationSeconds && set.durationSeconds > 0) {
            Text('限时 ' + Math.round(set.durationSeconds / 60) + ' 分钟')
              .fontSize(12).fontColor(Tokens.TEXT_SECONDARY).margin({ left: 8 })
          }
          if (set.pointsCost && set.pointsCost > 0) {
            Text('需 ' + String(set.pointsCost) + ' 积分').fontSize(12).fontColor(Tokens.AMBER).margin({ left: 8 })
          }
          if (set.price && set.price > 0) {
            Text('¥' + Formatters.scoreText(set.price)).fontSize(12).fontColor(Tokens.DANGER).margin({ left: 8 })
          }
        }.width('100%').margin({ top: 4 })
      }.alignItems(HorizontalAlign.Start).width('100%')
      .onClick(() => this.openSet(set))
    }
  }
}

// ============================ 我的 ============================

@Component
struct ProfileTab {
  @Link activeTab: number;
  @State displayName: string = '同学';
  @State username: string = '';

  aboutToAppear(): void {
    if (SessionStore.userJson) {
      try {
        const user = JSON.parse(SessionStore.userJson) as User;
        this.displayName = user.realName ? user.realName : (user.username ? user.username : '同学');
        this.username = user.username ? user.username : '';
      } catch (e) {
        this.displayName = '同学';
      }
    }
  }

  private logout(): void {
    AlertDialog.show({
      title: '退出登录',
      message: '确认退出当前账号？',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '退出',
        action: () => {
          repo.logout().catch(() => {}).then(() => {
            SessionStore.clear().then(() => {
              router.replaceUrl({ url: 'pages/LoginPage' });
            });
          });
        }
      }
    });
  }

  build() {
    Scroll() {
      Column({ space: 2 }) {
        Row() {
          Text('个人中心').fontSize(20).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
        }.width('100%').padding({ top: 10, bottom: 6 })

        CardContainer() {
          Row({ space: 16 }) {
            Stack({ alignContent: Alignment.Center }) {
              Circle({ width: 56, height: 56 }).fill(Tokens.PRIMARY)
              Text(this.displayName.substring(0, 1))
                .fontSize(22).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
            }.width(56).height(56)
            Column({ space: 4 }) {
              Text(this.username.length > 0 ? this.username : '在线考试学员')
                .fontSize(17).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
              Text(this.displayName).fontSize(13).fontColor(Tokens.TEXT_SECONDARY)
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          }.width('100%').padding({ left: 16, right: 16, top: 20, bottom: 20 })
        }

        CardContainer() {
          Column() {
            ListRow({ title: '我的成绩', tileLabel: '绩', tileFg: Tokens.AMBER, tileBg: Tokens.AMBER_SOFT,
              onTap: () => { router.pushUrl({ url: 'pages/ScorePage' }); } })
            DividerLine()
            ListRow({ title: '成绩申诉', tileLabel: '诉', tileFg: Tokens.CORAL, tileBg: Tokens.CORAL_SOFT,
              onTap: () => { router.pushUrl({ url: 'pages/AppealPage' }); } })
            DividerLine()
            ListRow({ title: '考试日历', tileLabel: '日', tileFg: Tokens.ACCENT, tileBg: Tokens.ACCENT_SOFT,
              onTap: () => { router.pushUrl({ url: 'pages/CalendarPage' }); } })
            DividerLine()
            ListRow({ title: '消息通知', tileLabel: '信', tileFg: Tokens.SKY, tileBg: Tokens.SKY_SOFT,
              onTap: () => { router.pushUrl({ url: 'pages/NotificationPage' }); } })
            DividerLine()
            ListRow({ title: '在线练习', tileLabel: '练', tileFg: Tokens.ACCENT, tileBg: Tokens.ACCENT_SOFT,
              onTap: () => { this.activeTab = 2; } })
            DividerLine()
            ListRow({ title: '我的错题集', tileLabel: '错', tileFg: Tokens.DANGER, tileBg: Tokens.DANGER_SOFT,
              onTap: () => { router.pushUrl({ url: 'pages/WrongPage' }); } })
            DividerLine()
            ListRow({ title: '考试组进度', tileLabel: '组', tileFg: Tokens.VIOLET, tileBg: Tokens.VIOLET_SOFT,
              onTap: () => { router.pushUrl({ url: 'pages/ExamGroupPage' }); } })
            DividerLine()
            ListRow({ title: '会员中心', tileLabel: '会', tileFg: Tokens.AMBER, tileBg: Tokens.AMBER_SOFT,
              onTap: () => { router.pushUrl({ url: 'pages/MemberPage' }); } })
            DividerLine()
            ListRow({ title: '个人分析', tileLabel: '析', tileFg: Tokens.VIOLET, tileBg: Tokens.VIOLET_SOFT,
              onTap: () => { router.pushUrl({ url: 'pages/AnalysisPage' }); } })
            DividerLine()
            ListRow({ title: '设备管理', tileLabel: '备', tileFg: Tokens.SLATE, tileBg: Tokens.SLATE_SOFT,
              onTap: () => { router.pushUrl({ url: 'pages/DevicePage' }); } })
          }.width('100%')
        }

        CardContainer() {
          Column() {
            ListRow({ title: '修改密码', tileLabel: '密', tileFg: Tokens.PRIMARY, tileBg: Tokens.PRIMARY_SOFT,
              onTap: () => { router.pushUrl({ url: 'pages/ResetPasswordPage' }); } })
          }.width('100%')
        }

        Text('退出登录')
          .width('100%').height(50).textAlign(TextAlign.Center).margin({ top: 20 })
          .fontSize(15).fontWeight(FontWeight.Medium).fontColor(Tokens.DANGER)
          .backgroundColor(Tokens.DANGER_SOFT).borderRadius(Tokens.RADIUS_LG)
          .onClick(() => { this.logout(); })
        Row().height(20)
      }
      .width('100%').padding({ left: 16, right: 16, bottom: 16 })
    }
    .width('100%').height('100%').backgroundColor(Tokens.BACKGROUND)
  }
}
