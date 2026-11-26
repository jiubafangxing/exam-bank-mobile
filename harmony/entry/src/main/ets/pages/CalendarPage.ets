import { repo } from '../common/repo/CandidateRepository';
import { CalendarItem } from '../common/model/Models';
import { Tokens } from '../common/theme/Tokens';
import { CardContainer, TagPill, LoadingView, ErrorBanner, SmallAction, EmptyView } from '../components/Common';

@Entry
@Component
struct CalendarPage {
  @State list: CalendarItem[] = [];
  @State loading: boolean = true;
  @State error: string = '';
  @State selectedDate: string = '';
  @State selectHint: string = '';

  aboutToAppear(): void {
    this.load();
  }

  async load(): Promise<void> {
    try {
      this.list = await repo.calendar();
      this.error = '';
    } catch (e) {
      this.error = (e as Error).message;
    } finally {
      this.loading = false;
    }
  }

  private pad(value: number): string {
    return value < 10 ? '0' + value : String(value);
  }

  private chooseDate(): void {
    DatePickerDialog.show({
      start: new Date(2020, 0, 1),
      end: new Date(2035, 11, 31),
      selected: new Date(),
      onDateAccept: (value: Date) => {
        this.selectedDate = value.getFullYear() + '-' + this.pad(value.getMonth() + 1) + '-' + this.pad(value.getDate());
        let count = 0;
        for (let i = 0; i < this.list.length; i++) {
          const start = this.list[i].startTime ? this.list[i].startTime : '';
          if (start.indexOf(this.selectedDate) === 0) count++;
        }
        this.selectHint = this.selectedDate + (count > 0 ? ' 有 ' + String(count) + ' 场考试' : ' 无考试安排');
      }
    });
  }

  build() {
    Column() {
      Row() {
        Text('考试日历').fontSize(18).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
        SmallAction({ label: '选择日期', onTap: () => { this.chooseDate(); } })
      }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 4 })
      if (this.selectHint.length > 0) {
        Text(this.selectHint).fontSize(12).fontColor(Tokens.PRIMARY).width('100%').padding({ left: 16, right: 16, bottom: 4 })
      }
      if (this.loading) {
        LoadingView()
      } else if (this.error.length > 0) {
        Column() { ErrorBanner({ message: this.error }) }.margin(16)
      } else if (this.list.length === 0) {
        EmptyView({ text: '暂无考试安排' })
      } else {
        Scroll() {
          Column({ space: 8 }) {
            ForEach(this.list, (item: CalendarItem) => {
              CardContainer() {
                Row() {
                  Column({ space: 4 }) {
                    Text(item.examName ? item.examName : (item.title ? item.title : '')).fontSize(15).fontWeight(FontWeight.Medium)
                    Text((item.startTime ? item.startTime : (item.date ? item.date : ''))
                      + ' ~ ' + (item.endTime ? item.endTime : ''))
                      .fontSize(12).fontColor(Tokens.TEXT_SECONDARY)
                  }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                  if (item.status) {
                    TagPill({ label: item.status })
                  } else if (item.type) {
                    TagPill({ label: item.type })
                  }
                }.width('100%')
              }
            }, (item: CalendarItem, index: number) => index.toString())
          }.padding(16)
        }.layoutWeight(1)
      }
    }
    .width('100%').height('100%').backgroundColor(Tokens.BACKGROUND)
  }
}
