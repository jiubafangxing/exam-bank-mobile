// 与 Android / iOS / H5 对齐的数据模型（字段名保持一致，新增字段全部可缺省）
export interface User {
  id?: string;
  username?: string;
  realName?: string;
  userType?: string;
  roles?: string[];
}

export interface TenantMembership {
  tenantId?: string;
  tenantCode?: string;
  tenantName?: string;
  domain?: string;
  isDefault?: boolean;
}

export interface DeviceAlert {
  newDevice?: boolean;
  requireConfirm?: boolean;
  deviceId?: string;
  deviceName?: string;
  message?: string;
}

export interface LoginResponse {
  token?: string;
  user?: User;
  tenantId?: string;
  tenantCode?: string;
  requiresTenantSelection?: boolean;
  tenants?: TenantMembership[];
  deviceAlert?: DeviceAlert;
}

export interface TenantContextView {
  tenantId?: string;
  tenantCode?: string;
  requiresTenantSelection?: boolean;
  tenants?: TenantMembership[];
}

export interface AuthMeta {
  tenantMode?: string;
  smsEnabled?: boolean;
  wechatEnabled?: boolean;
}

export interface AuthOperationResult {
  sent?: boolean;
  reset?: boolean;
  updated?: boolean;
  bound?: boolean;
  unbound?: boolean;
  authorized?: boolean;
  current?: boolean;
  message?: string;
  status?: string;
  awardedPoints?: number;
}

export interface ExamSummary {
  id?: string;
  name?: string;
  startTime?: string;
  endTime?: string;
  durationSeconds?: number;
  status?: string;
  paperName?: string;
  totalScore?: number;
  attemptStatus?: string;
  accessMode?: string;
  campaignCode?: string;
  orderNo?: string;
  payStatus?: string;
  score?: number;
  startEpochMillis?: string;
  endEpochMillis?: string;
  coverUrl?: string;
  intro?: string;
  tags?: string;
  displayPrice?: number;
}

export interface OpenExamSummary {
  id?: string;
  name?: string;
  status?: string;
  accessMode?: string;
  startTime?: string;
  endTime?: string;
  durationSeconds?: number;
  totalScore?: number;
  price?: number;
  orderNo?: string;
  payStatus?: string;
  eligibility?: string;
  startEpochMillis?: string;
  endEpochMillis?: string;
}

export interface ExamOption {
  key?: string;
  text?: string;
  content?: string;
}

export interface InteractionChoice {
  key?: string;
  content?: string;
}

export interface InteractionGap {
  key?: string;
  content?: string;
}

export interface InteractionHotspot {
  key?: string;
  content?: string;
  shape?: string;
  coords?: string;
}

export interface InteractionSet {
  choices?: InteractionChoice[];
}

export interface InteractionData {
  choices?: InteractionChoice[];
  items?: InteractionChoice[];
  sets?: InteractionSet[];
  gaps?: InteractionGap[];
  gapChoices?: InteractionChoice[];
  inlineChoices?: InteractionChoice[];
  hotspots?: InteractionHotspot[];
  hottexts?: InteractionChoice[];
  imageUrl?: string;
  imageWidth?: number;
  imageHeight?: number;
  min?: number;
  max?: number;
  step?: number;
  audioUrl?: string;
  imageAlt?: string;
}

export interface CompositeCapabilities {
  audio?: boolean;
  sharedOptions?: boolean;
  dependentAnswers?: boolean;
  lineBased?: boolean;
  crossCourse?: boolean;
  shuffleChildren?: boolean;
  audioUrl?: string;
  imageUrl?: string;
}

export interface QuestionGroupView {
  groupNo?: string;
  kind?: string;
  title?: string;
  material?: string;
  materialFormat?: string;
  layout?: string;
  capabilities?: CompositeCapabilities;
  scoringMode?: string;
}

export interface Question {
  paperQuestionId?: string;
  questionId?: string;
  type?: string;
  typeCode?: string;
  stem?: string;
  score?: number;
  sortNo?: number;
  options?: ExamOption[];
  blanks?: number;
  interactionType?: string;
  interaction?: InteractionData;
  group?: QuestionGroupView;
}

export interface Answer {
  paperQuestionId?: string;
  questionId?: string;
  answerJson?: string;
  answerText?: string;
  flagged?: boolean;
}

export interface AntiCheatRuntime {
  enabled?: boolean;
  faceRequired?: boolean;
  livenessRequired?: boolean;
  faceRandomCheckMinutes?: number;
  faceOnSwitch?: boolean;
  fullscreenRequired?: boolean;
  blockCopyPaste?: boolean;
  blockContextMenu?: boolean;
  detectDevtools?: boolean;
  screenshotDetection?: boolean;
  watermark?: boolean;
  singleDevice?: boolean;
  heartbeatIntervalSeconds?: number;
  networkLossGraceSeconds?: number;
  lockSeconds?: number;
  autoSubmitEnabled?: boolean;
}

export interface AttemptState {
  attemptId?: string;
  examId?: string;
  attemptNo?: number;
  status?: string;
  startedAt?: string;
  deadlineAt?: string;
  serverTime?: string;
  examName?: string;
  paperName?: string;
  totalScore?: number;
  passScore?: number;
  durationSeconds?: number;
  questions?: Question[];
  answers?: Answer[];
  serverEpochMillis?: string;
  deadlineEpochMillis?: string;
  antiCheat?: AntiCheatRuntime;
  locked?: boolean;
  lockedUntil?: string;
}

export interface SaveAnswerRequest {
  answerJson?: string | null;
  answerText?: string | null;
  flagged: boolean;
}

export interface SaveAck {
  savedAt?: string;
}

export interface Heartbeat {
  serverTime?: string;
  deadlineAt?: string;
  remainingSeconds?: number;
  serverEpochMillis?: string;
  deadlineEpochMillis?: string;
  riskScore?: number;
  riskLevel?: string;
  locked?: boolean;
  lockedUntil?: string;
  actions?: string[];
  warning?: string;
}

export interface EventRequest {
  eventType: string;
  clientTime?: string;
  detail?: string;
  severity?: string;
  source?: string;
  deviceId?: string;
}

export interface EventAck {
  receivedAt?: string;
  receivedEpochMillis?: string;
  riskScore?: number;
  riskLevel?: string;
  locked?: boolean;
  lockedUntil?: string;
  actions?: string[];
  warning?: string;
}

export interface SubmitResult {
  attemptId?: string;
  examId?: string;
  objectiveScore?: number;
  objectiveTotal?: number;
  subjectiveScore?: number;
  subjectiveTotal?: number;
  totalScore?: number;
  isPassed?: boolean | null;
  correctCount?: number;
  wrongCount?: number;
  pendingCount?: number;
  auto?: boolean;
  submittedAt?: string;
  submittedEpochMillis?: string;
}

export interface HomeItem {
  id?: string;
  title?: string;
  name?: string;
  summary?: string;
  intro?: string;
  description?: string;
  category?: string;
  coverUrl?: string;
  avatarUrl?: string;
  imageUrl?: string;
  path?: string;
  url?: string;
  tag?: string;
  linkUrl?: string;
  label?: string;
  icon?: string;
  publishAt?: string;
  createdAt?: string;
  attemptStatus?: string;
  startEpochMillis?: string;
  durationSeconds?: number;
  componentType?: string;
}

export interface HomeConfig {
  items?: HomeItem[];
}

export interface HomeComponent {
  id?: string;
  componentType?: string;
  title?: string;
  items?: HomeItem[];
  config?: HomeConfig;
}

export interface Article {
  id?: string;
  title?: string;
  summary?: string;
  content?: string;
  coverUrl?: string;
  category?: string;
  categoryId?: string;
  author?: string;
  publishAt?: string;
  viewCount?: number;
  createdAt?: string;
}

export interface ArticleCategory {
  id?: string;
  name?: string;
  code?: string;
}

export interface Teacher {
  id?: string;
  name?: string;
  title?: string;
  subject?: string;
  orgName?: string;
  intro?: string;
  avatarUrl?: string;
}

export interface NotificationItem {
  id?: string;
  title?: string;
  content?: string;
  type?: string;
  read?: boolean;
  createdAt?: string;
  linkUrl?: string;
}

export interface CalendarItem {
  id?: string;
  title?: string;
  examName?: string;
  date?: string;
  startTime?: string;
  endTime?: string;
  status?: string;
  type?: string;
  examId?: string;
}

export interface ScorePoint {
  label?: string;
  value?: number;
}

export interface AnalysisView {
  totalExams?: number;
  attendedExams?: number;
  averageScore?: number;
  avgScore?: number;
  highestScore?: number;
  lowestScore?: number;
  passRate?: number;
  studyMinutes?: number;
  weakestTypes?: string[];
  weakPoints?: string[];
  trend?: ScorePoint[];
}

export interface AppealRequest {
  reason: string;
  expectedScore?: string;
  attemptId?: string;
  paperQuestionId?: string;
  examId?: string;
  questionId?: string;
}

export interface AppealItem {
  id?: string;
  examId?: string;
  examName?: string;
  questionNo?: number;
  questionStem?: string;
  questionId?: string;
  paperQuestionId?: string;
  reason?: string;
  expectedScore?: number;
  status?: string;
  reply?: string;
  createdAt?: string;
}

export interface PracticeSet {
  id?: string;
  name?: string;
  title?: string;
  description?: string;
  questionCount?: number;
  totalScore?: number;
  category?: string;
  coverUrl?: string;
  mode?: string;
  durationSeconds?: number;
  pointsCost?: number;
  price?: number;
  accessMode?: string;
  unlocked?: boolean;
  joined?: boolean;
  lockReason?: string;
}

export interface PracticeTrendItem {
  recordId?: string;
  time?: string;
  correctRate?: number;
}

export interface PracticeWrongDistribution {
  courseId?: string;
  courseName?: string;
  wrongCount?: number;
}

export interface PracticeWeakPoint {
  kpId?: string;
  kpName?: string;
  wrongCount?: number;
}

export interface PracticeSummary {
  correctRate?: number;
  totalRecords?: number;
  totalAnswered?: number;
  wrongQuestions?: number;
}

export interface PracticeStatistics {
  totalRecords?: number;
  finishedRecords?: number;
  averageAccuracy?: number;
  totalQuestions?: number;
  correctQuestions?: number;
  summary?: PracticeSummary;
  trend?: PracticeTrendItem[];
  wrongDistribution?: PracticeWrongDistribution[];
  weakPoints?: PracticeWeakPoint[];
}

export interface PracticeRecord {
  recordId?: string;
  setId?: string;
  setName?: string;
  title?: string;
  attemptNo?: number;
  answeredCount?: number;
  questionCount?: number;
  status?: string;
  question?: Question;
  questions?: Question[];
  answers?: Answer[];
  currentIndex?: number;
  totalQuestions?: number;
  correctCount?: number;
  wrongCount?: number;
  awardedPoints?: number;
}

export interface PracticeAnswerRequest {
  questionId: string;
  answerJson?: string;
  answerText?: string;
  elapsedMs?: number;
}

export interface WrongOption {
  key?: string;
  text?: string;
  content?: string;
  correct?: boolean;
}

export interface InteractionItem {
  key: string;
  content: string;
}

export interface WrongQuestion {
  id?: string;
  questionId?: string;
  questionType?: string;
  typeCode?: string;
  interactionType?: string;
  stem?: string;
  options?: WrongOption[];
  interaction?: InteractionData;
  interactionItems?: InteractionItem[];
  group?: QuestionGroupView;
  answerText?: string;
  expectedText?: string;
  displayAnswer?: string;
  analysis?: string;
  sourceType?: string;
  wrongCount?: number;
  mastered?: boolean;
  lastWrongAt?: string;
}

export interface ExamGroupItem {
  examId?: string;
  examName?: string;
  sortNo?: number;
  passScore?: number;
  status?: string;
}

export interface ExamGroup {
  id?: string;
  name?: string;
  description?: string;
  groupType?: string;
  passScore?: number;
  passed?: boolean;
  passedCount?: number;
  requiredCount?: number;
  examCount?: number;
  completedCount?: number;
  items?: ExamGroupItem[];
  startTime?: string;
  endTime?: string;
  status?: string;
}

export interface RankingRow {
  rank?: number;
  userId?: string;
  memberNo?: string;
  name?: string;
  avatarUrl?: string;
  levelCode?: string;
  score?: number;
  averageScore?: number;
  points?: number;
  classId?: string;
  className?: string;
  participants?: number;
  isMe?: boolean;
}

export interface ClassItem {
  id?: string;
  name?: string;
  description?: string;
  memberCount?: number;
  studentCount?: number;
  price?: number;
  joinStatus?: string;
  joinMode?: string;
  joined?: boolean;
  inviteCode?: string;
  coverUrl?: string;
}

export interface PointsRedeem {
  enabled?: boolean;
  cost?: number;
  days?: number;
  levelName?: string;
  description?: string;
}

export interface PointsRules {
  practiceComplete?: number;
  practicePerfect?: number;
  practiceDailyLimit?: number;
}

export interface MemberProfile {
  userId?: string;
  realName?: string;
  levelName?: string;
  levelCode?: string;
  vipExpireAt?: string;
  points?: number;
  pointsBalance?: number;
  growth?: number;
  nextLevelPoints?: number;
  benefits?: string[];
}

export interface MemberLevel {
  id?: string;
  code?: string;
  name?: string;
  durationDays?: number;
  description?: string;
  price?: number;
  minPoints?: number;
  benefits?: string[];
  benefitsJson?: string;
}

export interface PointsProfile {
  pointsBalance?: number;
  totalEarned?: number;
  totalSpent?: number;
  redeem?: PointsRedeem;
  rules?: PointsRules;
}

export interface PointsLog {
  id?: string;
  sourceName?: string;
  remark?: string;
  changeAmount?: number;
  balanceAfter?: number;
  createdAt?: string;
}

export interface PointsLogPage {
  list?: PointsLog[];
  total?: number;
}

export interface OrderItem {
  id?: string;
  orderNo?: string;
  bizType?: string;
  bizId?: string;
  title?: string;
  amount?: number;
  status?: string;
  createdAt?: string;
}

export interface FacePhotoStatus {
  status?: string;
  photoUrl?: string;
}

export interface FaceVerifyResult {
  result?: string;
  similarity?: number;
  verifiedAt?: string;
}

export interface FaceStatus {
  collected?: boolean;
  verified?: boolean;
  required?: boolean;
  livenessRequired?: boolean;
  photo?: FacePhotoStatus;
  latestVerify?: FaceVerifyResult;
  message?: string;
}

export interface FaceLog {
  id?: string;
  scene?: string;
  result?: string;
  livenessStatus?: string;
  similarity?: number;
  verifiedAt?: string;
  createdAt?: string;
}

export interface FaceUploadResponse {
  url?: string;
}

export interface DeviceAuthView {
  authorized?: boolean;
  deviceId?: string;
  deviceName?: string;
  message?: string;
}

export interface DeviceItem {
  id?: string;
  deviceId?: string;
  deviceName?: string;
  deviceType?: string;
  trusted?: boolean;
  current?: boolean;
  lastLoginAt?: string;
  loginCount?: number;
}

export interface Envelope {
  code?: number;
  message?: string;
  data?: Object;
}

export interface ExamRouteParams {
  examId?: string;
  attemptId?: string;
  recordId?: string;
  setId?: string;
  articleId?: string;
  articleCategoryId?: string;
}

export interface TabRouteParams {
  tab?: number;
}

export interface BizRouteParams {
  bizType?: string;
  bizId?: string;
}

export interface ReviewScore {
  totalScore?: number;
}

export interface ReviewQuestion {
  paperQuestionId?: string;
  questionId?: string;
  typeCode?: string;
  interactionType?: string;
  interaction?: InteractionData;
  group?: QuestionGroupView;
  correct?: boolean | null;
  score?: number;
  stem?: string;
  options?: ExamOption[];
  myAnswerJson?: string;
  expected?: string[];
  analysis?: string;
}

export interface AttemptReview {
  allowed?: boolean;
  policy?: string;
  attemptId?: string;
  examId?: string;
  score?: ReviewScore;
  questions?: ReviewQuestion[];
}

export interface ScoreRecord {
  id?: string;
  examId?: string;
  examName?: string;
  totalScore?: number;
  objectiveScore?: number;
  subjectiveScore?: number;
  status?: string;
  publishedAt?: string;
}

export interface ScorePage {
  records?: ScoreRecord[];
  total?: number;
  page?: number;
  size?: number;
}

export interface PracticeVerdict {
  correct?: boolean | null;
  expected?: string[];
  expectedKeys?: string[];
  expectedText?: string;
  analysis?: string;
  answeredCount?: number;
  correctCount?: number;
  wrongCount?: number;
}
