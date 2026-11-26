import { ApiClient } from '../net/ApiClient';
import {
  AuthMeta, AuthOperationResult, LoginResponse, TenantMembership, TenantContextView, User,
  ExamSummary, OpenExamSummary, AttemptState, SaveAnswerRequest, SaveAck, Heartbeat,
  EventRequest, EventAck, SubmitResult, HomeComponent, Article, ArticleCategory, Teacher,
  NotificationItem, CalendarItem, AnalysisView, AppealItem, PracticeSet, PracticeStatistics,
  PracticeRecord, PracticeAnswerRequest, WrongQuestion, ExamGroup, RankingRow, ClassItem,
  MemberProfile, MemberLevel, OrderItem, FaceStatus, FaceLog, DeviceAuthView,
  AttemptReview, ScorePage, PracticeVerdict, FaceUploadResponse,
  DeviceItem, PointsProfile, PointsLogPage, AppealRequest
} from '../model/Models';


interface LoginBody { username: string; password: string; tenantId?: string; tenantCode?: string; }
interface OtpBody { phone: string; scene: string; }
interface SmsLoginBody { phone: string; code: string; tenantId?: string; tenantCode?: string; }
interface RegisterBody { username: string; password: string; realName: string; phone: string; }
interface ResetPasswordBody { phone: string; code: string; newPassword: string; }
interface SwitchTenantBody { tenantId: string; }
interface JoinClassBody { password?: string; }
interface CreateOrderBody { bizType: string; bizId: string; }
interface PracticeStartBody { password?: string; qrToken?: string; }
interface FaceCollectBody { photoUrl: string; }
interface FaceVerifyBody { photoUrl?: string; examId?: string; livenessStatus?: string; }
interface DeviceBindBody { deviceId: string; deviceName: string; deviceType: string; }

export class CandidateRepository {
  private client: ApiClient;

  constructor(client: ApiClient) {
    this.client = client;
  }

  // 认证
  async meta(): Promise<AuthMeta> {
    return await this.client.get('/auth/meta') as AuthMeta;
  }

  async logout(): Promise<Object> {
    return await this.client.post('/auth/logout');
  }

  async login(username: string, password: string, tenantId?: string, tenantCode?: string): Promise<LoginResponse> {
    const body = JSON.stringify({ username: username, password: password, tenantId: tenantId, tenantCode: tenantCode } as LoginBody);
    return await this.client.post('/auth/login', body) as LoginResponse;
  }

  async sendOtp(phone: string, scene: string = 'login'): Promise<AuthOperationResult> {
    return await this.client.post('/auth/send-otp', JSON.stringify({ phone: phone, scene: scene } as OtpBody)) as AuthOperationResult;
  }

  async smsLogin(phone: string, code: string, tenantId?: string, tenantCode?: string): Promise<LoginResponse> {
    const body = JSON.stringify({ phone: phone, code: code, tenantId: tenantId, tenantCode: tenantCode } as SmsLoginBody);
    return await this.client.post('/auth/login-sms', body) as LoginResponse;
  }

  async register(username: string, password: string, realName: string, phone: string): Promise<LoginResponse> {
    const body = JSON.stringify({ username: username, password: password, realName: realName, phone: phone } as RegisterBody);
    return await this.client.post('/auth/register', body) as LoginResponse;
  }

  async resetPassword(phone: string, code: string, newPassword: string): Promise<AuthOperationResult> {
    const body = JSON.stringify({ phone: phone, code: code, newPassword: newPassword } as ResetPasswordBody);
    return await this.client.post('/auth/reset-password', body) as AuthOperationResult;
  }

  async me(): Promise<User> {
    return await this.client.get('/auth/me') as User;
  }

  async tenantContext(): Promise<TenantContextView> {
    return await this.client.get('/auth/tenant-context') as TenantContextView;
  }

  async memberships(): Promise<TenantMembership[]> {
    return await this.client.get('/auth/memberships') as TenantMembership[];
  }

  async switchTenant(tenantId: string): Promise<LoginResponse> {
    return await this.client.post('/auth/switch-tenant', JSON.stringify({ tenantId: tenantId } as SwitchTenantBody)) as LoginResponse;
  }

  // 考试
  async exams(params?: Map<string, string>): Promise<ExamSummary[]> {
    return await this.client.get('/exams', params) as ExamSummary[];
  }

  async openExams(): Promise<OpenExamSummary[]> {
    return await this.client.get('/exams/open') as OpenExamSummary[];
  }

  async payOpenExam(examId: string): Promise<OpenExamSummary> {
    return await this.client.post('/exams/' + examId + '/pay') as OpenExamSummary;
  }

  async startExam(examId: string, password?: string, qrToken?: string): Promise<AttemptState> {
    const headers = new Map<string, string>();
    if (password) headers.set('X-Exam-Password', password);
    if (qrToken) headers.set('X-Exam-Qr-Token', qrToken);
    return await this.client.post('/exams/' + examId + '/attempts', undefined, headers) as AttemptState;
  }

  async attempt(attemptId: string): Promise<AttemptState> {
    return await this.client.get('/attempts/' + attemptId) as AttemptState;
  }

  async saveAnswer(attemptId: string, paperQuestionId: string, body: SaveAnswerRequest): Promise<SaveAck> {
    return await this.client.put('/attempts/' + attemptId + '/answers/' + paperQuestionId, JSON.stringify(body)) as SaveAck;
  }

  async heartbeat(attemptId: string): Promise<Heartbeat> {
    return await this.client.post('/attempts/' + attemptId + '/heartbeat') as Heartbeat;
  }

  async reportEvent(attemptId: string, body: EventRequest): Promise<EventAck> {
    return await this.client.post('/attempts/' + attemptId + '/events', JSON.stringify(body)) as EventAck;
  }

  async submit(attemptId: string): Promise<SubmitResult> {
    return await this.client.post('/attempts/' + attemptId + '/submit') as SubmitResult;
  }

  async result(attemptId: string): Promise<SubmitResult> {
    return await this.client.get('/attempts/' + attemptId + '/result') as SubmitResult;
  }

  async review(attemptId: string): Promise<AttemptReview> {
    return await this.client.get('/attempts/' + attemptId + '/review') as AttemptReview;
  }

  // 成绩 / 通知 / 日历 / 分析 / 申诉
  async scores(page: number = 1, size: number = 20): Promise<ScorePage> {
    const query = new Map<string, string>();
    query.set('page', String(page));
    query.set('size', String(size));
    return await this.client.get('/scores', query) as ScorePage;
  }

  async notifications(): Promise<NotificationItem[]> {
    return await this.client.get('/notifications') as NotificationItem[];
  }

  async markNotificationRead(id: string): Promise<Object> {
    return await this.client.post('/notifications/' + id + '/read');
  }

  async markAllNotificationsRead(): Promise<Object> {
    return await this.client.post('/notifications/read-all');
  }

  async calendar(): Promise<CalendarItem[]> {
    return await this.client.get('/calendar') as CalendarItem[];
  }

  async analysis(): Promise<AnalysisView> {
    return await this.client.get('/analysis') as AnalysisView;
  }

  async appeals(): Promise<AppealItem[]> {
    return await this.client.get('/appeals') as AppealItem[];
  }

  async createAppeal(examId: string, reason: string): Promise<Object> {
    return await this.submitAppeal({ examId: examId, reason: reason });
  }

  async submitAppeal(body: AppealRequest): Promise<Object> {
    return await this.client.post('/appeals', JSON.stringify(body));
  }

  // 练习
  async practiceSets(): Promise<PracticeSet[]> {
    return await this.client.get('/practice-sets') as PracticeSet[];
  }

  async practiceStatistics(): Promise<PracticeStatistics> {
    return await this.client.get('/practice-sets/statistics') as PracticeStatistics;
  }

  async practiceStart(setId: string, password?: string, qrToken?: string): Promise<PracticeRecord> {
    const body = JSON.stringify({ password: password, qrToken: qrToken } as PracticeStartBody);
    return await this.client.post('/practice-sets/' + setId + '/start', body) as PracticeRecord;
  }

  async practiceState(recordId: string): Promise<PracticeRecord> {
    return await this.client.get('/practice-sets/records/' + recordId) as PracticeRecord;
  }

  async practiceAnswer(recordId: string, body: PracticeAnswerRequest): Promise<PracticeVerdict> {
    return await this.client.post('/practice-sets/records/' + recordId + '/answers', JSON.stringify(body)) as PracticeVerdict;
  }

  async practiceFinish(recordId: string): Promise<AuthOperationResult> {
    return await this.client.post('/practice-sets/records/' + recordId + '/finish') as AuthOperationResult;
  }

  async practiceAbandon(recordId: string): Promise<Object> {
    return await this.client.post('/practice-sets/records/' + recordId + '/abandon');
  }

  // 错题
  async wrongQuestions(sourceType?: string, includeMastered?: boolean): Promise<WrongQuestion[]> {
    const query = new Map<string, string>();
    if (sourceType) query.set('sourceType', sourceType);
    if (includeMastered !== undefined) query.set('includeMastered', includeMastered ? 'true' : 'false');
    return await this.client.get('/wrong-questions', query) as WrongQuestion[];
  }

  async masterWrong(rowId: string): Promise<Object> {
    return await this.client.post('/wrong-questions/' + rowId + '/master');
  }

  async unmasterWrong(rowId: string): Promise<Object> {
    return await this.client.post('/wrong-questions/' + rowId + '/unmaster');
  }

  // 考试组 / 排行
  async examGroups(): Promise<ExamGroup[]> {
    return await this.client.get('/exam-groups') as ExamGroup[];
  }

  async examGroupDetail(id: string): Promise<ExamGroup> {
    return await this.client.get('/exam-groups/' + id) as ExamGroup;
  }

  async ranking(examId: string): Promise<RankingRow[]> {
    return await this.client.get('/exams/' + examId + '/ranking') as RankingRow[];
  }

  async examReview(examId: string): Promise<AttemptReview> {
    return await this.client.get('/exams/' + examId + '/review') as AttemptReview;
  }

  async pointsRanking(limit: number = 50): Promise<RankingRow[]> {
    const query = new Map<string, string>();
    query.set('limit', String(limit));
    return await this.client.get('/rankings/points', query) as RankingRow[];
  }

  async classRanking(limit: number = 20): Promise<RankingRow[]> {
    const query = new Map<string, string>();
    query.set('limit', String(limit));
    return await this.client.get('/rankings/classes', query) as RankingRow[];
  }

  // 班级
  async myClasses(): Promise<ClassItem[]> {
    return await this.client.get('/classes/mine') as ClassItem[];
  }

  async classes(params?: Map<string, string>): Promise<ClassItem[]> {
    return await this.client.get('/classes', params) as ClassItem[];
  }

  async classDetail(id: string): Promise<ClassItem> {
    return await this.client.get('/classes/' + id) as ClassItem;
  }

  async joinClass(id: string, password?: string): Promise<Object> {
    return await this.client.post('/classes/' + id + '/join', JSON.stringify({ password: password } as JoinClassBody));
  }

  // 会员 / 订单
  async memberProfile(): Promise<MemberProfile> {
    return await this.client.get('/member/profile') as MemberProfile;
  }

  async memberLevels(): Promise<MemberLevel[]> {
    return await this.client.get('/member/levels') as MemberLevel[];
  }

  async pointsProfile(): Promise<PointsProfile> {
    return await this.client.get('/member/points') as PointsProfile;
  }

  async pointsLogs(pageNo: number = 1, pageSize: number = 20): Promise<PointsLogPage> {
    const query = new Map<string, string>();
    query.set('pageNo', String(pageNo));
    query.set('pageSize', String(pageSize));
    return await this.client.get('/member/points/logs', query) as PointsLogPage;
  }

  async redeemVipByPoints(): Promise<AuthOperationResult> {
    return await this.client.post('/member/points/redeem-vip') as AuthOperationResult;
  }

  async orders(): Promise<OrderItem[]> {
    return await this.client.get('/orders') as OrderItem[];
  }

  async createOrder(bizType: string, bizId: string): Promise<OrderItem> {
    return await this.client.post('/orders', JSON.stringify({ bizType: bizType, bizId: bizId } as CreateOrderBody)) as OrderItem;
  }

  async payOrder(id: string): Promise<Object> {
    return await this.client.post('/orders/' + id + '/pay');
  }

  async cancelOrder(id: string): Promise<Object> {
    return await this.client.post('/orders/' + id + '/cancel');
  }

  // 内容
  async home(): Promise<HomeComponent[]> {
    return await this.client.get('/home') as HomeComponent[];
  }

  async articles(params?: Map<string, string>): Promise<Article[]> {
    return await this.client.get('/articles', params) as Article[];
  }

  async article(id: string): Promise<Article> {
    return await this.client.get('/articles/' + id) as Article;
  }

  async articleCategories(): Promise<ArticleCategory[]> {
    return await this.client.get('/article-categories') as ArticleCategory[];
  }

  async showcaseTeachers(): Promise<Teacher[]> {
    return await this.client.get('/teachers/showcase') as Teacher[];
  }

  // 人脸 / 设备
  async faceStatus(): Promise<FaceStatus> {
    return await this.client.get('/face/status') as FaceStatus;
  }

  async faceCollect(photoUrl: string): Promise<Object> {
    return await this.client.post('/face/collect', JSON.stringify({ photoUrl: photoUrl } as FaceCollectBody));
  }

  async faceVerify(photoUrl?: string, examId?: string, livenessStatus?: string): Promise<Object> {
    return await this.client.post('/face/verify', JSON.stringify({ photoUrl: photoUrl, examId: examId, livenessStatus: livenessStatus } as FaceVerifyBody));
  }

  async faceUpload(data: ArrayBuffer, filename: string = 'face.jpg'): Promise<FaceUploadResponse> {
    return await this.client.postMultipart('/face/upload', data, filename) as FaceUploadResponse;
  }

  async faceLogs(): Promise<FaceLog[]> {
    return await this.client.get('/face/logs') as FaceLog[];
  }

  async bindDevice(deviceId: string, deviceName: string, deviceType: string): Promise<Object> {
    return await this.client.post('/auth/device/bind', JSON.stringify({ deviceId: deviceId, deviceName: deviceName, deviceType: deviceType } as DeviceBindBody));
  }

  async unbindDevice(deviceId: string): Promise<Object> {
    return await this.client.post('/auth/device/unbind?deviceId=' + encodeURIComponent(deviceId));
  }

  async deviceAuth(): Promise<DeviceAuthView> {
    return await this.client.get('/auth/device/auth') as DeviceAuthView;
  }

  async devices(): Promise<DeviceItem[]> {
    return await this.client.get('/auth/devices') as DeviceItem[];
  }

  async trustDevice(deviceId: string): Promise<DeviceItem[]> {
    return await this.client.post('/auth/devices/' + encodeURIComponent(deviceId) + '/trust') as DeviceItem[];
  }
}

export const repo: CandidateRepository = new CandidateRepository(new ApiClient());
