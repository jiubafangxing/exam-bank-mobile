import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { repo } from '../common/repo/CandidateRepository';
import { PointsLog, PointsProfile } from '../common/model/Models';
import { Tokens } from '../common/theme/Tokens';
import { CardContainer, TagPill, LoadingView, ErrorBanner, EmptyView, SmallAction } from '../components/Common';

@Entry
@Component
struct PointsPage {
  @State profile: PointsProfile = {};
  @State logs: PointsLog[] = [];
  @State total: number = 0;
  @State pageNo: number = 1;
  @State loading: boolean = true;
  @State loadingMore: boolean = false;
  @State redeeming: boolean = false;
  @State error: string = '';

  aboutToAppear(): void {
    this.loadProfile();
    this.loadLogs(1);
  }

  async loadProfile(): Promise<void> {
    try {
      this.profile = await repo.pointsProfile();
      this.error = '';
    } catch (e) {
      this.error = (e as Error).message;
    } finally {
      this.loading = false;
    }
  }

  async loadLogs(page: number): Promise<void> {
    try {
      const data = await repo.pointsLogs(page, 20);
      const list = data.list ? data.list : [];
      this.logs = page === 1 ? list : this.logs.concat(list);
      this.total = data.total ? data.total : this.logs.length;
      this.pageNo = page;
      this.error = '';
    } catch (e) {
      this.error = (e as Error).message;
    } finally {
      this.loading = false;
    }
  }

  private canRedeem(): boolean {
    const redeem = this.profile.redeem;
    if (!redeem || redeem.enabled !== true) return false;
    return (this.profile.pointsBalance ? this.profile.pointsBalance : 0) >= (redeem.cost ? redeem.cost : 0);
  }

  private redeemButtonText(): string {
    const redeem = this.profile.redeem;
    if (!redeem || redeem.enabled !== true) return '暂未开放兑换';
    if ((this.profile.pointsBalance ? this.profile.pointsBalance : 0) < (redeem.cost ? redeem.cost : 0)) return '积分不足';
    return '立即兑换 ' + String(redeem.days ? redeem.days : 0) + ' 天' + (redeem.levelName ? redeem.levelName : '会员');
  }

  private async redeem(): Promise<void> {
    const redeem = this.profile.redeem;
    if (!redeem || redeem.enabled !== true) return;
    AlertDialog.show({
      title: '确认兑换',
      message: '确认消耗 ' + String(redeem.cost ? redeem.cost : 0) + ' 积分，兑换 '
        + String(redeem.days ? redeem.days : 0) + ' 天' + (redeem.levelName ? redeem.levelName : '会员') + '？',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '确认兑换',
        action: () => { this.doRedeem(); }
      }
    });
  }

  private async doRedeem(): Promise<void> {
    this.redeeming = true;
    try {
      const result = await repo.redeemVipByPoints();
      promptAction.showToast({ message: result.message ? result.message : '兑换成功' });
      await this.loadProfile();
      await this.loadLogs(1);
    } catch (e) {
      promptAction.showToast({ message: (e as Error).message });
    } finally {
      this.redeeming = false;
    }
  }

  private formatTime(value?: string): string {
    return value ? value.replace('T', ' ').substring(0, 16) : '';
  }

  private hasMore(): boolean {
    return this.logs.length < this.total;
  }

  build() {
    Column() {
      Row({ space: 10 }) {
        Text('返回')
          .fontSize(12).fontColor(Tokens.PRIMARY)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .backgroundColor(Tokens.PRIMARY_SOFT).borderRadius(14)
          .onClick(() => { router.back(); })
        Text('我的积分').fontSize(18).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
        SmallAction({ label: '会员中心', onTap: () => { router.pushUrl({ url: 'pages/MemberPage' }); } })
      }.width('100%').padding({ left: 14, right: 14, top: 10, bottom: 10 }).backgroundColor(Tokens.SURFACE)

      if (this.loading) {
        LoadingView()
      } else if (this.error.length > 0) {
        Column() { ErrorBanner({ message: this.error }) }.margin(16)
      } else {
        Scroll() {
          Column({ space: 12 }) {
            Column({ space: 4 }) {
              Text('当前积分').fontSize(13).fontColor('#D9FFFFFF')
              Text(String(this.profile.pointsBalance ? this.profile.pointsBalance : 0))
                .fontSize(38).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
              Row({ space: 18 }) {
                Text('累计获得 ' + String(this.profile.totalEarned ? this.profile.totalEarned : 0))
                  .fontSize(12).fontColor('#D9FFFFFF')
                Text('累计使用 ' + String(this.profile.totalSpent ? this.profile.totalSpent : 0))
                  .fontSize(12).fontColor('#D9FFFFFF')
              }
            }
            .alignItems(HorizontalAlign.Start)
            .width('100%').padding(20)
            .linearGradient({ angle: 135, colors: [[Tokens.PRIMARY, 0], ['#3B82C4', 1]] })
            .borderRadius(16)

            CardContainer() {
              Column({ space: 10 }) {
                Row({ space: 10 }) {
                  Column({ space: 4 }) {
                    Text('积分兑换会员').fontSize(16).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
                    Text(this.profile.redeem && this.profile.redeem.description
                      ? this.profile.redeem.description : '暂无可兑换会员')
                      .fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
                  }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                  TagPill({
                    label: String(this.profile.redeem && this.profile.redeem.cost ? this.profile.redeem.cost : 0) + ' 积分',
                    fg: Tokens.WARNING,
                    bg: Tokens.WARNING_SOFT
                  })
                }.width('100%')
                Button(this.redeemButtonText())
                  .width('100%').height(44).borderRadius(Tokens.RADIUS_PILL)
                  .backgroundColor(this.canRedeem() ? Tokens.PRIMARY : Tokens.BORDER_STRONG)
                  .fontColor('#FFFFFF')
                  .enabled(this.canRedeem() && !this.redeeming)
                  .onClick(() => { this.redeem(); })
              }.width('100%')
            }

            CardContainer() {
              Column({ space: 8 }) {
                Text('积分规则').fontSize(15).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
                Row() {
                  Text('完成一次练习').fontSize(13).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
                  Text('+' + String(this.profile.rules && this.profile.rules.practiceComplete ? this.profile.rules.practiceComplete : 0) + ' 积分')
                    .fontSize(13).fontColor(Tokens.SUCCESS)
                }.width('100%')
                Row() {
                  Text('练习全部答对').fontSize(13).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
                  Text('额外 +' + String(this.profile.rules && this.profile.rules.practicePerfect ? this.profile.rules.practicePerfect : 0) + ' 积分')
                    .fontSize(13).fontColor(Tokens.SUCCESS)
                }.width('100%')
                Row() {
                  Text('每日练习积分上限').fontSize(13).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
                  Text(String(this.profile.rules && this.profile.rules.practiceDailyLimit ? this.profile.rules.practiceDailyLimit : 0) + ' 积分')
                    .fontSize(13).fontColor(Tokens.TEXT_SECONDARY)
                }.width('100%')
                Text('积分可用于参加积分练习、兑换会员；积分明细可在下方查看。')
                  .fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
              }.alignItems(HorizontalAlign.Start).width('100%')
            }

            CardContainer() {
              Column({ space: 4 }) {
                Text('积分明细').fontSize(15).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
                if (this.logs.length === 0) {
                  EmptyView({ text: '暂无积分记录' })
                } else {
                  ForEach(this.logs, (item: PointsLog, index: number) => {
                    Row({ space: 10 }) {
                      Column({ space: 3 }) {
                        Text(item.sourceName ? item.sourceName : '积分变动')
                          .fontSize(14).fontColor(Tokens.TEXT_PRIMARY)
                        Text((item.remark ? item.remark : '') + ' · ' + this.formatTime(item.createdAt))
                          .fontSize(11).fontColor(Tokens.TEXT_SECONDARY).maxLines(1)
                      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                      Column({ space: 2 }) {
                        Text(((item.changeAmount ? item.changeAmount : 0) >= 0 ? '+' : '')
                          + String(item.changeAmount ? item.changeAmount : 0))
                          .fontSize(15).fontWeight(FontWeight.Bold)
                          .fontColor((item.changeAmount ? item.changeAmount : 0) >= 0 ? Tokens.SUCCESS : Tokens.DANGER)
                        Text('余额 ' + String(item.balanceAfter ? item.balanceAfter : 0))
                          .fontSize(10).fontColor(Tokens.TEXT_TERTIARY)
                      }.alignItems(HorizontalAlign.End)
                    }.width('100%').padding({ top: 9, bottom: 9 })
                    if (index < this.logs.length - 1) {
                      Divider().color(Tokens.BORDER)
                    }
                  }, (item: PointsLog, index: number) => index.toString())
                }
                if (this.hasMore()) {
                  Text('加载更多')
                    .width('100%').height(40).textAlign(TextAlign.Center)
                    .fontSize(13).fontColor(Tokens.PRIMARY)
                    .onClick(() => { this.loadLogs(this.pageNo + 1); })
                }
              }.alignItems(HorizontalAlign.Start).width('100%')
            }
            Row().height(20)
          }.padding(16)
        }.layoutWeight(1)
      }
    }
    .width('100%').height('100%').backgroundColor(Tokens.BACKGROUND)
  }
}
