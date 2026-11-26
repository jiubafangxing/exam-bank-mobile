import router from '@ohos.router';
import { repo } from '../common/repo/CandidateRepository';
import { Teacher } from '../common/model/Models';
import { Tokens } from '../common/theme/Tokens';
import { CardContainer, LoadingView, ErrorBanner, EmptyView } from '../components/Common';

@Entry
@Component
struct TeacherPage {
  @State list: Teacher[] = [];
  @State loading: boolean = true;
  @State error: string = '';

  aboutToAppear(): void {
    this.load();
  }

  async load(): Promise<void> {
    try {
      this.list = await repo.showcaseTeachers();
      this.error = '';
    } catch (e) {
      this.error = (e as Error).message;
    } finally {
      this.loading = false;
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
        Text('教师风采').fontSize(18).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
      }.width('100%').padding({ left: 14, right: 14, top: 10, bottom: 10 }).backgroundColor(Tokens.SURFACE)
      if (this.loading) {
        LoadingView()
      } else if (this.error.length > 0) {
        Column() { ErrorBanner({ message: this.error }) }.margin(16)
      } else if (this.list.length === 0) {
        EmptyView({ text: '暂无教师风采' })
      } else {
        Scroll() {
          Column({ space: 8 }) {
            ForEach(this.list, (teacher: Teacher) => {
              CardContainer() {
                Row({ space: 14 }) {
                  if (teacher.avatarUrl) {
                    Image(teacher.avatarUrl).width(56).height(56).borderRadius(28).objectFit(ImageFit.Cover)
                  } else {
                    Text((teacher.name ? teacher.name : '?').substring(0, 1))
                      .fontSize(20).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
                      .width(56).height(56).textAlign(TextAlign.Center)
                      .backgroundColor(Tokens.PRIMARY).borderRadius(28)
                  }
                  Column({ space: 4 }) {
                    Row({ space: 6 }) {
                      Text(teacher.name ? teacher.name : '').fontSize(16).fontWeight(FontWeight.Medium)
                      if (teacher.title) {
                        Text(teacher.title).fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
                      }
                    }
                    Text((teacher.subject ? teacher.subject : '教师')
                      + (teacher.orgName ? ' · ' + teacher.orgName : ''))
                      .fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
                    if (teacher.intro) {
                      Text(teacher.intro).fontSize(12).fontColor(Tokens.TEXT_SECONDARY).maxLines(3)
                    }
                  }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                }.width('100%')
              }
            }, (teacher: Teacher, index: number) => index.toString())
          }.padding(16)
        }.layoutWeight(1)
      }
    }
    .width('100%').height('100%').backgroundColor(Tokens.BACKGROUND)
  }
}
