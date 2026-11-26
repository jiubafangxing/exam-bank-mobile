import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import common from '@ohos.app.ability.common';
import { repo } from '../common/repo/CandidateRepository';
import { SessionStore } from '../common/storage/SessionStore';
import { DeviceItem } from '../common/model/Models';
import { Tokens } from '../common/theme/Tokens';
import { CardContainer, TagPill, LoadingView, ErrorBanner, EmptyView, SmallAction } from '../components/Common';

@Entry
@Component
struct DevicePage {
  @State deviceId: string = '';
  @State devices: DeviceItem[] = [];
  @State loading: boolean = true;
  @State error: string = '';

  aboutToAppear(): void {
    this.init();
  }

  async init(): Promise<void> {
    const context = getContext(this) as common.UIAbilityContext;
    this.deviceId = await SessionStore.deviceId(context);
    SessionStore.deviceIdValue = this.deviceId;
    await this.load();
  }

  async load(): Promise<void> {
    this.loading = true;
    try {
      this.devices = await repo.devices();
      this.error = '';
    } catch (e) {
      this.error = (e as Error).message;
    } finally {
      this.loading = false;
    }
  }

  private currentDevice(): DeviceItem {
    for (let i = 0; i < this.devices.length; i++) {
      const item = this.devices[i];
      if (item.current === true || item.deviceId === this.deviceId) return item;
    }
    return { deviceName: '当前 HarmonyOS 设备', deviceType: 'MOBILE', current: true, trusted: true };
  }

  private typeText(type?: string): string {
    const value = (type ? type : '').toUpperCase();
    if (value === 'MOBILE') return '手机';
    if (value === 'TABLET') return '平板';
    if (value === 'PC') return '电脑';
    return 'HarmonyOS 设备';
  }

  private formatTime(value?: string): string {
    return value ? value.replace('T', ' ').substring(0, 16) : '—';
  }

  private async trust(device: DeviceItem): Promise<void> {
    try {
      this.devices = await repo.trustDevice(device.deviceId ? device.deviceId : '');
      promptAction.showToast({ message: '已信任该设备' });
    } catch (e) {
      promptAction.showToast({ message: (e as Error).message });
    }
  }

  private unbind(device: DeviceItem): void {
    AlertDialog.show({
      title: '解绑设备',
      message: '确认解绑「' + (device.deviceName ? device.deviceName : '该设备')
        + '」？该设备上的登录状态将立即失效，下次登录会重新绑定。',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '解绑',
        action: () => { this.doUnbind(device); }
      }
    });
  }

  private async doUnbind(device: DeviceItem): Promise<void> {
    try {
      await repo.unbindDevice(device.deviceId ? device.deviceId : '');
      const isCurrent = device.current === true || device.deviceId === this.deviceId;
      if (isCurrent) {
        await SessionStore.clear();
        promptAction.showToast({ message: '已解绑，当前设备已退出登录' });
        router.replaceUrl({ url: 'pages/LoginPage' });
        return;
      }
      promptAction.showToast({ message: '已解绑，该设备登录状态已清除' });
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
        Text('设备管理').fontSize(18).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
        SmallAction({ label: '刷新', onTap: () => { this.load(); } })
      }.width('100%').padding({ left: 14, right: 14, top: 10, bottom: 10 }).backgroundColor(Tokens.SURFACE)

      if (this.loading) {
        LoadingView()
      } else if (this.error.length > 0) {
        Column() { ErrorBanner({ message: this.error }) }.margin(16)
      } else {
        Scroll() {
          Column({ space: 10 }) {
            Row({ space: 10 }) {
              Text('盾').fontSize(14).fontColor(Tokens.PRIMARY).width(30).height(30).textAlign(TextAlign.Center)
                .backgroundColor(Tokens.PRIMARY_SOFT).borderRadius(15)
              Column({ space: 3 }) {
                Text('登录自动绑定设备').fontSize(13).fontWeight(FontWeight.Bold).fontColor(Tokens.PRIMARY)
                Text('当前设备会在登录时自动登记，无需手动输入设备编号。如发现陌生设备，可将其解绑。')
                  .fontSize(12).fontColor(Tokens.PRIMARY_DARK)
              }.alignItems(HorizontalAlign.Start).layoutWeight(1)
            }
            .width('100%').padding(12)
            .backgroundColor(Tokens.PRIMARY_SOFT).borderRadius(12)

            Column({ space: 4 }) {
              Text('当前设备').fontSize(12).fontColor('#D9FFFFFF')
              Text(this.currentDevice().deviceName ? this.currentDevice().deviceName : '当前设备')
                .fontSize(18).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
              Text(this.typeText(this.currentDevice().deviceType) + ' · 已自动绑定')
                .fontSize(12).fontColor('#D9FFFFFF')
            }
            .alignItems(HorizontalAlign.Start)
            .width('100%').padding(16)
            .linearGradient({ angle: 135, colors: [[Tokens.PRIMARY, 0], ['#3B82C4', 1]] })
            .borderRadius(14)

            Text('已绑定设备').fontSize(15).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY)
              .width('100%').margin({ top: 6 })

            if (this.devices.length === 0) {
              EmptyView({ text: '暂无绑定设备，重新登录后会自动绑定' })
            } else {
              ForEach(this.devices, (device: DeviceItem, index: number) => {
                CardContainer() {
                  Row({ space: 10 }) {
                    Text(this.typeText(device.deviceType))
                      .fontSize(12).fontColor(Tokens.PRIMARY).width(44).height(44).textAlign(TextAlign.Center)
                      .backgroundColor(Tokens.PRIMARY_SOFT).borderRadius(12)
                    Column({ space: 4 }) {
                      Row({ space: 6 }) {
                        Text(device.deviceName ? device.deviceName : '我的设备')
                          .fontSize(14).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY).maxLines(1)
                        if (device.current === true) {
                          TagPill({ label: '当前设备', fg: Tokens.SUCCESS, bg: Tokens.SUCCESS_SOFT })
                        }
                        if (device.trusted === false) {
                          TagPill({ label: '未信任', fg: Tokens.WARNING, bg: Tokens.WARNING_SOFT })
                        }
                      }.width('100%')
                      Text(this.typeText(device.deviceType) + ' · 最近登录 ' + this.formatTime(device.lastLoginAt)
                        + (device.loginCount ? ' · 登录 ' + String(device.loginCount) + ' 次' : ''))
                        .fontSize(11).fontColor(Tokens.TEXT_SECONDARY).maxLines(1)
                    }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                    Column({ space: 6 }) {
                      if (device.trusted === false) {
                        SmallAction({ label: '信任', onTap: () => { this.trust(device); } })
                      }
                      SmallAction({
                        label: '解绑',
                        color: Tokens.DANGER,
                        bg: Tokens.DANGER_SOFT,
                        onTap: () => { this.unbind(device); }
                      })
                    }.alignItems(HorizontalAlign.End)
                  }.width('100%')
                }
              }, (device: DeviceItem, index: number) => index.toString())
            }
            Row().height(16)
          }.padding(12)
        }.layoutWeight(1)
      }
    }
    .width('100%').height('100%').backgroundColor(Tokens.BACKGROUND)
  }
}
