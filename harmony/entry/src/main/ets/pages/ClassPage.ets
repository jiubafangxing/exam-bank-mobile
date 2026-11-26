import { ClassList } from '../components/ClassList';

@Entry
@Component
struct ClassPage {
  build() {
    Column() {
      ClassList()
    }
    .width('100%').height('100%')
  }
}
