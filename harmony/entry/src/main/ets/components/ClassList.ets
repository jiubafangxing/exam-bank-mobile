import promptAction from '@ohos.promptAction';
import { repo } from '../common/repo/CandidateRepository';
import { ClassItem } from '../common/model/Models';
import { Tokens } from '../common/theme/Tokens';
import { Formatters } from '../common/util/Formatters';
import { CardContainer, TagPill, LoadingView, ErrorBanner, EmptyView, SmallAction } from './Common';

@Component
export struct ClassList {
  @State tab: number = 0;
  @State keyword: string = '';
  @State paidFilter: string = '';
  @State sort: string = '';
  @State list: ClassItem[] = [];
  @State loading: boolean = true;
  @State error: string = '';
  @State hasPending: boolean = false;
  @State pendingId: string = '';
  @State pendingName: string = '';
  @State passwordInput: string = '';

  aboutToAppear(): void {
    this.load();
  }

  async load(): Promise<void> {
    this.loading = true;
    try {
      if (this.tab === 0) {
        const params = new Map<string, string>();
        if (this.keyword.length > 0) params.set('keyword', this.keyword);
        if (this.paidFilter.length > 0) params.set('paid', this.paidFilter);
        if (this.sort.length > 0) params.set('sort', this.sort);
        this.list = await repo.classes(params);
      } else {
        this.list = await repo.myClasses();
      }
      this.error = '';
    } catch (e) {
      this.error = (e as Error).message;
    } finally {
      this.loading = false;
    }
  }

  private joinModeText(mode?: string): string {
    switch ((mode ? mode : '').toUpperCase()) {
      case 'FREE': return '免费加入';
      case 'PASSWORD': return '密码加入';
      case 'PAID': return '付费加入';
      case 'APPROVAL': return '审核加入';
      default: return '加入';
    }
  }

  private async doJoin(id: string, password?: string): Promise<void> {
    try {
      const result = (await repo.joinClass(id, password)) as ClassItem;
      if (result.status === 'NEED_PAYMENT') {
        promptAction.showToast({ message: '请先支付' });
        return;
      }
      promptAction.showToast({ message: result.status === 'PENDING' ? '已提交，等待审核' : '已加入' });
      await this.load();
    } catch (e) {
      promptAction.showToast({ message: (e as Error).message });
    }
  }

  private join(item: ClassItem): void {
    const id = item.id ? item.id : '';
    const mode = (item.joinMode ? item.joinMode : '').toUpperCase();
    if (mode === 'PAID') {
      AlertDialog.show({
        title: '付费加入',
        message: '需支付 ¥' + Formatters.scoreText(item.price) + '，确认支付？',
        primaryButton: { value: '取消', action: () => {} },
        secondaryButton: {
          value: '确认支付',
          action: () => {
            repo.createOrder('CLASS', id).then((order) => {
              return repo.payOrder(order.id ? order.id : '');
            }).then(() => {
              return this.doJoin(id);
            }).catch((e: Error) => {
              promptAction.showToast({ message: e.message });
            });
          }
        }
      });
      return;
    }
    if (mode === 'PASSWORD') {
      this.pendingId = id;
      this.pendingName = item.name ? item.name : '';
      this.passwordInput = '';
      this.hasPending = true;
      return;
    }
    this.doJoin(id);
  }

  build() {
    Column() {
      Row() {
        Text('班级').fontSize(20).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
        Text('我的班级').fontSize(12).fontColor(this.tab === 1 ? Tokens.PRIMARY : Tokens.TEXT_SECONDARY)
          .padding({ left: 12, right: 12, top: 7, bottom: 7 })
          .backgroundColor(this.tab === 1 ? Tokens.PRIMARY_SOFT : Tokens.SURFACE).borderRadius(14)
          .onClick(() => { if (this.tab !== 1) { this.tab = 1; this.load(); } })
      }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 8 })

      Row({ space: 8 }) {
        TextInput({ placeholder: '搜索班级', text: this.keyword })
          .layoutWeight(1).height(42).backgroundColor(Tokens.SURFACE).borderRadius(10)
          .onChange((v: string) => { this.keyword = v; })
          .onSubmit(() => { this.load(); })
        Button('搜索').height(42).fontSize(13).backgroundColor(Tokens.PRIMARY)
          .onClick(() => { this.load(); })
      }.width('100%').padding({ left: 16, right: 16 })

      Flex({ wrap: FlexWrap.Wrap }) {
        this.chip('全部班级', this.paidFilter === '', () => { this.paidFilter = ''; this.load(); })
        this.chip('免费班级', this.paidFilter === 'false', () => { this.paidFilter = 'false'; this.load(); })
        this.chip('付费班级', this.paidFilter === 'true', () => { this.paidFilter = 'true'; this.load(); })
        this.chip('默认排序', this.sort === '', () => { this.sort = ''; this.load(); })
        this.chip('价格从低到高', this.sort === 'priceAsc', () => { this.sort = 'priceAsc'; this.load(); })
        this.chip('价格从高到低', this.sort === 'priceDesc', () => { this.sort = 'priceDesc'; this.load(); })
        this.chip('人数最多', this.sort === 'students', () => { this.sort = 'students'; this.load(); })
        this.chip('最新创建', this.sort === 'newest', () => { this.sort = 'newest'; this.load(); })
      }.width('100%').padding({ left: 16, right: 16, top: 10 })

      Row({ space: 8 }) {
        this.tabButton('全部班级', 0)
        this.tabButton('我的班级', 1)
      }.width('100%').padding({ left: 16, right: 16, top: 4, bottom: 8 })

      if (this.hasPending) {
        Column({ space: 8 }) {
          Text('班级密码 · ' + this.pendingName).fontSize(14).fontWeight(FontWeight.Medium)
          TextInput({ placeholder: '请输入班级加入密码', text: this.passwordInput })
            .type(InputType.Password).width('100%').height(42)
            .backgroundColor(Tokens.SURFACE_ALT).borderRadius(8)
            .onChange((v: string) => { this.passwordInput = v; })
          Row({ space: 12 }) {
            Button('加入').height(42).backgroundColor(Tokens.PRIMARY).fontColor('#FFFFFF')
              .onClick(() => {
                const id = this.pendingId;
                const pwd = this.passwordInput;
                this.hasPending = false;
                this.doJoin(id, pwd);
              })
            Button('取消').height(42).backgroundColor(Tokens.SURFACE).fontColor(Tokens.TEXT_SECONDARY)
              .onClick(() => { this.hasPending = false; })
          }
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .padding(14)
        .margin({ left: 16, right: 16, bottom: 8 })
        .backgroundColor(Tokens.SURFACE)
        .borderRadius(12)
      }

      if (this.loading) {
        LoadingView()
      } else if (this.error.length > 0) {
        Column() { ErrorBanner({ message: this.error }) }.margin(16)
      } else if (this.list.length === 0) {
        EmptyView({ text: '暂无班级' })
      } else {
        Scroll() {
          Column({ space: 10 }) {
            ForEach(this.list, (item: ClassItem, index: number) => {
              CardContainer() {
                Row({ space: 12 }) {
                  if (item.coverUrl && item.coverUrl.length > 0) {
                    Image(item.coverUrl).width(72).height(72).borderRadius(10).objectFit(ImageFit.Cover)
                  }
                  Column({ space: 4 }) {
                    Text(item.name ? item.name : '').fontSize(16).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY).maxLines(1)
                    Text(item.description ? item.description : '暂无简介')
                      .fontSize(12).fontColor(Tokens.TEXT_SECONDARY).maxLines(1)
                    Row({ space: 8 }) {
                      TagPill({ label: this.joinModeText(item.joinMode), fg: Tokens.PRIMARY, bg: Tokens.PRIMARY_SOFT })
                      if ((item.price ? item.price : 0) > 0) {
                        Text('¥' + Formatters.scoreText(item.price)).fontSize(12).fontWeight(FontWeight.Medium).fontColor(Tokens.DANGER)
                      }
                      Text(String(item.studentCount ? item.studentCount : (item.memberCount ? item.memberCount : 0)) + ' 人')
                        .fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
                    }
                  }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                  if (item.joined === true) {
                    TagPill({ label: '已加入', fg: Tokens.SUCCESS, bg: Tokens.SUCCESS_SOFT })
                  } else if (item.joinStatus === 'PENDING') {
                    TagPill({ label: '审核中', fg: Tokens.WARNING, bg: Tokens.WARNING_SOFT })
                  } else {
                    SmallAction({ label: '加入', onTap: () => { this.join(item); } })
                  }
                }.width('100%')
              }
            }, (item: ClassItem, index: number) => index.toString())
            Row().height(12)
          }.padding({ left: 16, right: 16, bottom: 16 })
        }.layoutWeight(1)
      }
    }
    .width('100%').height('100%').backgroundColor(Tokens.BACKGROUND)
  }

  @Builder
  chip(label: string, active: boolean, action: () => void) {
    Text(label)
      .fontSize(12)
      .fontColor(active ? '#FFFFFF' : Tokens.TEXT_SECONDARY)
      .backgroundColor(active ? Tokens.PRIMARY : Tokens.SURFACE)
      .borderRadius(999)
      .padding({ left: 12, right: 12, top: 6, bottom: 6 })
      .margin({ right: 8, bottom: 8 })
      .onClick(action)
  }

  @Builder
  tabButton(label: string, index: number) {
    Text(label)
      .fontSize(14)
      .fontColor(this.tab === index ? '#FFFFFF' : Tokens.TEXT_SECONDARY)
      .backgroundColor(this.tab === index ? Tokens.PRIMARY : Tokens.SURFACE)
      .borderRadius(999)
      .padding({ left: 18, right: 18, top: 8, bottom: 8 })
      .onClick(() => { if (this.tab !== index) { this.tab = index; this.load(); } })
  }
}
