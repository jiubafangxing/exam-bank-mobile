import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { repo } from '../common/repo/CandidateRepository';
import { MemberProfile, MemberLevel, OrderItem, BizRouteParams } from '../common/model/Models';
import { Tokens } from '../common/theme/Tokens';
import { Formatters } from '../common/util/Formatters';
import {
  CardContainer, TagPill, LoadingView, ErrorBanner, SectionHeader,
  EmptyView, GradientHero, SmallAction
} from '../components/Common';

@Entry
@Component
struct MemberPage {
  @State profile: MemberProfile = {};
  @State levels: MemberLevel[] = [];
  @State orders: OrderItem[] = [];
  @State loading: boolean = true;
  @State error: string = '';
  @State pendingBizType: string = '';
  @State pendingBizId: string = '';

  private autoPayDone: boolean = false;

  aboutToAppear(): void {
    const params = router.getParams() as BizRouteParams;
    if (params) {
      this.pendingBizType = params.bizType ? params.bizType : '';
      this.pendingBizId = params.bizId ? params.bizId : '';
    }
    this.load();
  }

  async load(): Promise<void> {
    try {
      this.profile = await repo.memberProfile();
      this.levels = await repo.memberLevels();
      this.orders = await repo.orders();
      this.error = '';
    } catch (e) {
      this.error = (e as Error).message;
    } finally {
      this.loading = false;
    }
    this.maybeAutoPay();
  }

  private findOrderIndex(): number {
    for (let i = 0; i < this.orders.length; i++) {
      const order = this.orders[i];
      if (order.bizType === this.pendingBizType && order.bizId === this.pendingBizId) {
        if (order.status === 'CREATED' || order.status === 'UNPAID' || order.status === 'PENDING' || order.status === 'PAID') {
          return i;
        }
      }
    }
    return -1;
  }

  private async maybeAutoPay(): Promise<void> {
    if (this.autoPayDone) return;
    if (this.pendingBizType.length === 0 || this.pendingBizId.length === 0) return;
    this.autoPayDone = true;
    try {
      const idx = this.findOrderIndex();
      let order: OrderItem = {};
      if (idx >= 0) {
        order = this.orders[idx];
      } else {
        order = await repo.createOrder(this.pendingBizType, this.pendingBizId);
      }
      if (order.status !== 'PAID') {
        await repo.payOrder(order.id ? order.id : '');
      }
      promptAction.showToast({ message: '支付成功' });
      await this.load();
    } catch (e) {
      promptAction.showToast({ message: (e as Error).message });
    }
  }

  private bizText(biz?: string): string {
    switch (biz) {
      case 'EXAM': return '考试订单';
      case 'PRACTICE': return '练习订单';
      case 'CLASS': return '班级订单';
      case 'VIP': return '会员订单';
      default: return biz ? biz : '订单';
    }
  }

  private statusText(status?: string): string {
    switch (status) {
      case 'CREATED':
      case 'UNPAID':
      case 'PENDING': return '待支付';
      case 'PAID': return '已支付';
      case 'CANCELLED': return '已取消';
      case 'CLOSED': return '已关闭';
      case 'REFUNDED': return '已退款';
      default: return status ? status : '';
    }
  }

  private statusColor(status?: string): string {
    switch (status) {
      case 'PAID': return Tokens.SUCCESS;
      case 'CREATED':
      case 'UNPAID':
      case 'PENDING': return Tokens.WARNING;
      case 'REFUNDED': return Tokens.DANGER;
      default: return Tokens.TEXT_SECONDARY;
    }
  }

  private statusBg(status?: string): string {
    switch (status) {
      case 'PAID': return Tokens.SUCCESS_SOFT;
      case 'CREATED':
      case 'UNPAID':
      case 'PENDING': return Tokens.WARNING_SOFT;
      case 'REFUNDED': return Tokens.DANGER_SOFT;
      default: return Tokens.SURFACE_ALT;
    }
  }

  private benefitsText(level: MemberLevel): string {
    const raw = level.benefitsJson ? level.benefitsJson : '';
    if (raw.length === 0) return '';
    try {
      const parsed = JSON.parse(raw) as Object;
      if (Array.isArray(parsed)) {
        const list = parsed as Object[];
        const parts: string[] = [];
        for (let i = 0; i < list.length; i++) parts.push(String(list[i]));
        return parts.join(' / ');
      }
    } catch (e) {
      return raw;
    }
    return raw;
  }

  private openPoints(): void {
    router.pushUrl({ url: 'pages/PointsPage' });
  }

  private async buy(level: MemberLevel): Promise<void> {
    try {
      const order = await repo.createOrder('VIP', level.code ? level.code : '');
      await repo.payOrder(order.id ? order.id : '');
      promptAction.showToast({ message: '开通成功' });
      await this.load();
    } catch (e) {
      promptAction.showToast({ message: (e as Error).message });
    }
  }

  private async pay(order: OrderItem): Promise<void> {
    try {
      await repo.payOrder(order.id ? order.id : '');
      promptAction.showToast({ message: '支付成功' });
      await this.load();
    } catch (e) {
      promptAction.showToast({ message: (e as Error).message });
    }
  }

  private async cancel(order: OrderItem): Promise<void> {
    try {
      await repo.cancelOrder(order.id ? order.id : '');
      promptAction.showToast({ message: '已取消' });
      await this.load();
    } catch (e) {
      promptAction.showToast({ message: (e as Error).message });
    }
  }

  build() {
    Column() {
      Row({ space: 10 }) {
        Text('返回')
          .fontSize(12).fontColor(Tokens.PRIMARY)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .backgroundColor(Tokens.PRIMARY_SOFT).borderRadius(14)
          .onClick(() => { router.back(); })
        Text('会员中心').fontSize(18).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
      }.width('100%').padding({ left: 14, right: 14, top: 10, bottom: 10 }).backgroundColor(Tokens.SURFACE)

      if (this.loading) {
        LoadingView()
      } else if (this.error.length > 0) {
        Column() { ErrorBanner({ message: this.error }) }.margin(16)
      } else {
        Scroll() {
          Column({ space: 2 }) {
            GradientHero({ gradientStart: Tokens.WARNING, gradientEnd: Tokens.AMBER }) {
              Row({ space: 12 }) {
                Column({ space: 4 }) {
                  Text((this.profile.realName ? this.profile.realName : '我') + ' · ' +
                    (this.profile.levelName ? this.profile.levelName :
                      (this.profile.levelCode === 'BASIC' || !this.profile.levelCode ? '基础会员' : (this.profile.levelCode ? this.profile.levelCode : ''))))
                    .fontSize(19).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
                  Text(this.profile.vipExpireAt && this.profile.vipExpireAt.length > 0
                    ? 'VIP 有效期至 ' + (this.profile.vipExpireAt ? this.profile.vipExpireAt : '')
                    : (this.profile.levelCode && this.profile.levelCode !== 'BASIC' ? '长期有效' : '基础会员，购买等级享专属考试与练习'))
                    .fontSize(12).fontColor('#E6FFFFFF')
                }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                Column({ space: 2 }) {
                  Text(String(this.profile.pointsBalance !== undefined ? this.profile.pointsBalance : (this.profile.points ? this.profile.points : 0)))
                    .fontSize(26).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
                  Text('积分余额 ›').fontSize(11).fontColor('#D9FFFFFF')
                }.alignItems(HorizontalAlign.End)
                .onClick(() => { this.openPoints(); })
              }.width('100%')
            }

            CardContainer() {
              Row({ space: 12 }) {
                Column({ space: 3 }) {
                  Text('积分中心').fontSize(15).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
                  Text('查看积分明细，使用积分参加练习或兑换会员')
                    .fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
                }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                Text('›').fontSize(20).fontColor(Tokens.TEXT_TERTIARY)
              }.width('100%').onClick(() => { this.openPoints(); })
            }.margin({ top: 10 })

            SectionHeader({ title: '会员等级' })
            if (this.levels.length === 0) {
              EmptyView({ text: '暂无在售等级' })
            } else {
              ForEach(this.levels, (level: MemberLevel, i: number) => {
                Column() {
                  CardContainer() {
                    Column({ space: 8 }) {
                      Row() {
                        Column({ space: 4 }) {
                          Text(level.name ? level.name : '').fontSize(15).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
                          Text(String(level.durationDays ? level.durationDays : 0) + ' 天 · ' + (level.description ? level.description : ''))
                            .fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
                          if (this.benefitsText(level).length > 0) {
                            Text(this.benefitsText(level)).fontSize(11).fontColor(Tokens.PRIMARY).maxLines(2)
                          }
                        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                        Text('¥' + Formatters.scoreText(level.price)).fontSize(16).fontWeight(FontWeight.Bold).fontColor(Tokens.DANGER)
                      }.width('100%')
                      Row() {
                        SmallAction({
                          label: this.profile.levelCode === level.code ? '续费' : '立即开通',
                          color: '#FFFFFF',
                          bg: this.profile.levelCode === level.code ? Tokens.WARNING : Tokens.PRIMARY,
                          onTap: () => { this.buy(level); }
                        })
                      }.width('100%')
                    }.alignItems(HorizontalAlign.Start).width('100%')
                  }
                }.margin({ bottom: 8 })
              }, (level: MemberLevel, i: number) => i.toString())
            }

            SectionHeader({ title: '我的订单' })
            if (this.orders.length === 0) {
              EmptyView({ text: '暂无订单' })
            } else {
              ForEach(this.orders, (order: OrderItem, i: number) => {
                Column() {
                  CardContainer() {
                    Column({ space: 8 }) {
                    Row() {
                      Column({ space: 4 }) {
                        Text(this.bizText(order.bizType) +
                          (order.bizType === 'VIP' && order.bizId ? ' / ' + (order.bizId ? order.bizId : '') : ''))
                          .fontSize(14).fontWeight(FontWeight.Medium).fontColor(Tokens.TEXT_PRIMARY)
                        Text((order.orderNo ? order.orderNo : '') + ' · ' + (order.createdAt ? order.createdAt : ''))
                          .fontSize(11).fontColor(Tokens.TEXT_SECONDARY)
                      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                      Column({ space: 4 }) {
                        Text('¥' + Formatters.scoreText(order.amount)).fontSize(15).fontWeight(FontWeight.Medium).fontColor(Tokens.DANGER)
                        TagPill({
                          label: this.statusText(order.status),
                          fg: this.statusColor(order.status),
                          bg: this.statusBg(order.status)
                        })
                      }.alignItems(HorizontalAlign.End)
                    }.width('100%')
                    if (order.status === 'CREATED' || order.status === 'UNPAID' || order.status === 'PENDING') {
                      Row({ space: 12 }) {
                        SmallAction({ label: '继续支付', onTap: () => { this.pay(order); } })
                        SmallAction({
                          label: '取消',
                          color: Tokens.TEXT_SECONDARY,
                          bg: Tokens.SURFACE_ALT,
                          onTap: () => { this.cancel(order); }
                        })
                      }.width('100%')
                    }
                    }.alignItems(HorizontalAlign.Start).width('100%')
                  }
                }.margin({ bottom: 8 })
              }, (order: OrderItem, i: number) => i.toString())
            }

            Row().height(16)
          }.padding(16)
        }.layoutWeight(1)
      }
    }
    .width('100%').height('100%').backgroundColor(Tokens.BACKGROUND)
  }
}
