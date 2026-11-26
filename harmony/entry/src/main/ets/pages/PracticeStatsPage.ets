import router from '@ohos.router';
import { repo } from '../common/repo/CandidateRepository';
import {
  PracticeStatistics, PracticeSummary, PracticeTrendItem, PracticeWeakPoint,
  PracticeWrongDistribution
} from '../common/model/Models';
import { Tokens } from '../common/theme/Tokens';
import {
  CardContainer, LoadingView, ErrorBanner, EmptyView, SectionHeader, StatTile, KeyValueRow
} from '../components/Common';

@Entry
@Component
struct PracticeStatsPage {
  @State stats: PracticeStatistics = {};
  @State loading: boolean = true;
  @State error: string = '';

  aboutToAppear(): void {
    this.load();
  }

  async load(): Promise<void> {
    try {
      this.stats = await repo.practiceStatistics();
      this.error = '';
    } catch (e) {
      this.error = (e as Error).message;
    } finally {
      this.loading = false;
    }
  }

  private summary(): PracticeSummary {
    if (this.stats.summary) return this.stats.summary;
    return {
      correctRate: Math.round((this.stats.averageAccuracy ? this.stats.averageAccuracy : 0) * 100),
      totalRecords: this.stats.totalRecords ? this.stats.totalRecords : 0,
      totalAnswered: this.stats.totalQuestions ? this.stats.totalQuestions : 0,
      wrongQuestions: (this.stats.totalQuestions ? this.stats.totalQuestions : 0)
        - (this.stats.correctQuestions ? this.stats.correctQuestions : 0)
    };
  }

  private formatTime(value?: string): string {
    return value ? value.replace('T', ' ').substring(0, 16) : '-';
  }

  build() {
    Column() {
      Row({ space: 10 }) {
        Text('返回')
          .fontSize(12).fontColor(Tokens.PRIMARY)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .backgroundColor(Tokens.PRIMARY_SOFT).borderRadius(14)
          .onClick(() => { router.back(); })
        Text('练习统计').fontSize(18).fontWeight(FontWeight.Bold).fontColor(Tokens.TEXT_PRIMARY).layoutWeight(1)
      }.width('100%').padding({ left: 14, right: 14, top: 10, bottom: 10 }).backgroundColor(Tokens.SURFACE)

      if (this.loading) {
        LoadingView()
      } else if (this.error.length > 0) {
        Column() { ErrorBanner({ message: this.error }) }.margin(16)
      } else {
        Scroll() {
          Column({ space: 10 }) {
            Row({ space: 8 }) {
              Column() {
                StatTile({ label: '正确率', value: String(this.summary().correctRate ? this.summary().correctRate : 0) + '%', tint: Tokens.SUCCESS, bg: Tokens.SUCCESS_SOFT })
              }.layoutWeight(1)
              Column() {
                StatTile({ label: '练习次数', value: String(this.summary().totalRecords ? this.summary().totalRecords : 0), tint: Tokens.PRIMARY, bg: Tokens.PRIMARY_SOFT })
              }.layoutWeight(1)
              Column() {
                StatTile({ label: '答题数', value: String(this.summary().totalAnswered ? this.summary().totalAnswered : 0), tint: Tokens.SKY, bg: Tokens.SKY_SOFT })
              }.layoutWeight(1)
              Column() {
                StatTile({ label: '错题数', value: String(this.summary().wrongQuestions ? this.summary().wrongQuestions : 0), tint: Tokens.DANGER, bg: Tokens.DANGER_SOFT })
              }.layoutWeight(1)
            }.width('100%')

            SectionHeader({ title: '最近趋势' })
            CardContainer() {
              Column() {
                if (!this.stats.trend || this.stats.trend.length === 0) {
                  EmptyView({ text: '暂无练习记录' })
                } else {
                  ForEach(this.stats.trend ? this.stats.trend : [], (item: PracticeTrendItem, index: number) => {
                    KeyValueRow({
                      label: this.formatTime(item.time),
                      value: String(item.correctRate ? item.correctRate : 0) + '%'
                    })
                  }, (item: PracticeTrendItem, index: number) => index.toString())
                }
              }.width('100%')
            }

            SectionHeader({ title: '错题分布' })
            CardContainer() {
              Column() {
                if (!this.stats.wrongDistribution || this.stats.wrongDistribution.length === 0) {
                  EmptyView({ text: '暂无错题分布' })
                } else {
                  ForEach(this.stats.wrongDistribution ? this.stats.wrongDistribution : [],
                    (item: PracticeWrongDistribution, index: number) => {
                      KeyValueRow({
                        label: item.courseName ? item.courseName : (item.courseId ? item.courseId : ''),
                        value: String(item.wrongCount ? item.wrongCount : 0) + ' 题'
                      })
                    }, (item: PracticeWrongDistribution, index: number) => index.toString())
                }
              }.width('100%')
            }

            SectionHeader({ title: '知识点薄弱项' })
            CardContainer() {
              Column() {
                if (!this.stats.weakPoints || this.stats.weakPoints.length === 0) {
                  EmptyView({ text: '暂无明显薄弱项' })
                } else {
                  ForEach(this.stats.weakPoints ? this.stats.weakPoints : [],
                    (item: PracticeWeakPoint, index: number) => {
                      KeyValueRow({
                        label: item.kpName ? item.kpName : (item.kpId ? item.kpId : ''),
                        value: String(item.wrongCount ? item.wrongCount : 0) + ' 次'
                      })
                    }, (item: PracticeWeakPoint, index: number) => index.toString())
                }
              }.width('100%')
            }
            Row().height(16)
          }.padding(16)
        }.layoutWeight(1)
      }
    }
    .width('100%').height('100%').backgroundColor(Tokens.BACKGROUND)
  }
}
