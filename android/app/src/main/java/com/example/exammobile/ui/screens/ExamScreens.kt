package com.example.exammobile.ui.screens

import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import com.example.exammobile.core.config.AppConfig
import com.example.exammobile.core.model.AppJson
import com.example.exammobile.core.model.ExamSummary
import com.example.exammobile.core.model.OpenExamSummary
import com.example.exammobile.core.model.Question
import com.example.exammobile.core.model.ReviewQuestion
import com.example.exammobile.core.model.ReviewView
import com.example.exammobile.core.model.SubmitResult
import com.example.exammobile.core.model.User
import com.example.exammobile.core.util.Formatters
import com.example.exammobile.core.util.UiState
import com.example.exammobile.data.CandidateRepository
import com.example.exammobile.ui.components.*
import com.example.exammobile.ui.navigation.AppNav
import com.example.exammobile.ui.theme.Tokens
import com.example.exammobile.ui.util.*
import com.example.exammobile.ui.viewmodel.ExamEvent
import com.example.exammobile.ui.viewmodel.ExamTakingViewModel
import com.example.exammobile.ui.viewmodel.LocalAnswer
import com.example.exammobile.ui.viewmodel.QuestionUnit
import com.example.exammobile.ui.viewmodel.AuthViewModel
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

private data class FilterOption(val label: String, val value: String)

private fun formatDateTime(value: String?): String {
    if (value.isNullOrBlank()) return "-"
    return value.replace("T", " ").take(16)
}

private fun formatEpoch(value: String?): String =
    Formatters.epochToDateTime(value).ifBlank { "时间待定" }

private fun examStatusText(status: String): String = when (status) {
    "ASSIGNED" -> "待开始"
    "IN_PROGRESS", "STARTED" -> "作答中"
    "SUBMITTED" -> "已交卷"
    "GRADING" -> "阅卷中"
    "GRADED" -> "已出分"
    "ABSENT" -> "缺考"
    "EXPIRED" -> "已过期"
    "REGISTERED" -> "待审核/缴费"
    "ELIGIBLE" -> "具备资格"
    "REJECTED" -> "未通过"
    "CANCELLED" -> "已取消"
    else -> status
}

private fun canStartExam(status: String): Boolean =
    status !in listOf("SUBMITTED", "GRADED", "REGISTERED", "REJECTED", "CANCELLED")

@Composable
private fun FilterDropdown(
    label: String,
    options: List<FilterOption>,
    selected: String,
    onSelect: (String) -> Unit
) {
    var expanded by remember { mutableStateOf(false) }
    val current = options.firstOrNull { it.value == selected }?.label ?: label
    Box {
        Row(
            Modifier
                .clip(RoundedCornerShape(999.dp))
                .background(Tokens.SurfaceAlt)
                .clickable { expanded = true }
                .padding(horizontal = 12.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(current, fontSize = 12.sp, color = Tokens.TextPrimary)
            Text(" ▾", fontSize = 11.sp, color = Tokens.TextTertiary)
        }
        DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
            options.forEach { option ->
                DropdownMenuItem(
                    text = { Text(option.label, fontSize = 13.sp) },
                    onClick = { expanded = false; onSelect(option.value) }
                )
            }
        }
    }
}

@Composable
fun ExamListScreen(repository: CandidateRepository, nav: AppNav, authVm: AuthViewModel) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var keyword by remember { mutableStateOf("") }
    var period by remember { mutableStateOf("") }
    var paidFilter by remember { mutableStateOf("") }
    var sort by remember { mutableStateOf("startAsc") }
    var reload by remember { mutableIntStateOf(0) }
    var passwordDialog by remember { mutableStateOf(false) }
    var passwordValue by remember { mutableStateOf("") }
    var pendingExam by remember { mutableStateOf<ExamSummary?>(null) }
    var pendingResult by remember { mutableStateOf(false) }

    val examsController = rememberRemote("exams-$keyword-$paidFilter-$sort-$reload") {
        repository.exams(buildMap {
            keyword.trim().takeIf { it.isNotBlank() }?.let { put("keyword", it) }
            if (paidFilter.isNotEmpty()) put("paid", paidFilter)
            if (sort.isNotEmpty()) put("sort", sort)
        })
    }
    val openController = rememberRemote("open-$reload") { repository.openExams() }

    fun openRegistration() {
        val base = AppConfig.registrationUrl.trimEnd('/')
        if (base.isBlank()) {
            context.toast("报名入口未配置")
            return
        }
        runCatching {
            context.startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW, android.net.Uri.parse("$base/campaigns")))
        }
    }

    fun launchExam(exam: ExamSummary, result: Boolean = false, password: String? = null) {
        scope.launch {
            runCatching { repository.startExam(exam.id, password) }
                .onSuccess { state ->
                    if (result || state.status in listOf("SUBMITTED", "GRADED")) {
                        nav.result(state.attemptId)
                    } else {
                        nav.examTaking(exam.id)
                    }
                }
                .onFailure { e ->
                    val message = e.userMessage()
                    if (password == null && message.contains("密码")) {
                        pendingExam = exam
                        pendingResult = result
                        passwordValue = ""
                        passwordDialog = true
                    } else {
                        context.toast(message)
                    }
                }
        }
    }

    fun startOpen(exam: OpenExamSummary) {
        when {
            exam.eligibility == "NEED_PAYMENT" -> scope.launch {
                runCatching { repository.payOpenExam(exam.id) }
                    .onSuccess {
                        context.toast("缴费成功，已加入考试")
                        reload += 1
                        launchExam(ExamSummary(id = exam.id, name = exam.name))
                    }
                    .onFailure { context.toast(it.userMessage()) }
            }
            exam.eligibility == "READY_TO_START" -> launchExam(ExamSummary(id = exam.id, name = exam.name))
            exam.accessMode == "REGISTER" || exam.accessMode == "APPROVAL" -> openRegistration()
            else -> context.toast(openConditionText(exam))
        }
    }

    PageScaffold(
        title = "我的考试",
        onBack = { nav.home() },
        navText = "首页",
        actions = {
            Text(
                "退出",
                color = Tokens.Primary,
                fontSize = 13.sp,
                fontWeight = FontWeight.Medium,
                modifier = Modifier.padding(end = 16.dp).clickable { authVm.logout() }
            )
        }
    ) { padding ->
        Column(
            Modifier.padding(padding).fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = PagePadding, vertical = 10.dp)
        ) {
            SectionCard(Modifier.padding(top = 12.dp)) {
                OutlinedTextField(
                    value = keyword,
                    onValueChange = { keyword = it },
                    placeholder = { Text("搜索考试名称", fontSize = 13.sp) },
                    singleLine = true,
                    leadingIcon = { Icon(Icons.Filled.Search, contentDescription = null, tint = Tokens.TextTertiary) },
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(14.dp),
                    colors = OutlinedTextFieldDefaults.colors(
                        focusedBorderColor = Tokens.Primary,
                        unfocusedBorderColor = Tokens.Border,
                        focusedContainerColor = Tokens.Surface,
                        unfocusedContainerColor = Tokens.SurfaceAlt.copy(alpha = 0.5f)
                    )
                )
                Spacer(Modifier.height(10.dp))
                Row(
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.horizontalScroll(rememberScrollState())
                ) {
                    FilterDropdown("全部时间", listOf(
                        FilterOption("全部时间", ""),
                        FilterOption("未开始", "UPCOMING"),
                        FilterOption("进行中", "ONGOING"),
                        FilterOption("已结束", "ENDED")
                    ), period) { period = it }
                    FilterDropdown("全部", listOf(
                        FilterOption("全部", ""),
                        FilterOption("免费", "false"),
                        FilterOption("付费", "true")
                    ), paidFilter) { paidFilter = it }
                    FilterDropdown("时间从早到晚", listOf(
                        FilterOption("时间从早到晚", "startAsc"),
                        FilterOption("名称", "name")
                    ), sort) { sort = it }
                    SmallAction("筛选") { reload += 1 }
                }
            }

            val now = System.currentTimeMillis()
            fun matchPeriod(start: String?, end: String?): Boolean {
                if (period.isBlank()) return true
                val startAt = start?.let { runCatching { java.time.Instant.parse(it).toEpochMilli() }.getOrNull() }
                    ?: start?.let { runCatching { java.time.OffsetDateTime.parse(it).toInstant().toEpochMilli() }.getOrNull() }
                val endAt = end?.let { runCatching { java.time.Instant.parse(it).toEpochMilli() }.getOrNull() }
                    ?: end?.let { runCatching { java.time.OffsetDateTime.parse(it).toInstant().toEpochMilli() }.getOrNull() }
                return when (period) {
                    "UPCOMING" -> startAt != null && startAt > now
                    "ONGOING" -> (startAt == null || startAt <= now) && (endAt == null || endAt >= now)
                    "ENDED" -> endAt != null && endAt < now
                    else -> true
                }
            }

            val assigned = (examsController.state as? UiState.Success)?.data.orEmpty()
                .filter { matchPeriod(it.startTime, it.endTime) }
            val openAll = (openController.state as? UiState.Success)?.data.orEmpty()
            val assignedIds = assigned.map { it.id }.toSet()
            val openVisible = openAll.filter { it.id !in assignedIds && matchPeriod(it.startTime, it.endTime) }

            AsyncContent(
                state = examsController.state,
                onRetry = { examsController.reload() },
                emptyCheck = { list -> list.none { matchPeriod(it.startTime, it.endTime) } },
                emptyText = "暂无考试"
            ) { list ->
                list.filter { matchPeriod(it.startTime, it.endTime) }.forEach { exam ->
                    ExamCard(exam, onStart = { launchExam(exam) }, onResult = { launchExam(exam, result = true) })
                }
            }

            if (openVisible.isNotEmpty()) {
                SectionHeader(title = "开放考试")
                openVisible.forEach { exam ->
                    OpenExamCard(exam, registration = {
                        if (exam.accessMode == "REGISTER" || exam.accessMode == "APPROVAL") openRegistration()
                        else startOpen(exam)
                    })
                }
            }
            Spacer(Modifier.height(24.dp))
        }
    }

    if (passwordDialog && pendingExam != null) {
        AlertDialog(
            onDismissRequest = { passwordDialog = false },
            title = { Text("请输入考试密码") },
            text = {
                OutlinedTextField(
                    value = passwordValue,
                    onValueChange = { passwordValue = it },
                    placeholder = { Text("请输入考试密码", fontSize = 13.sp) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
            },
            confirmButton = {
                TextButton(onClick = {
                    val exam = pendingExam
                    val asResult = pendingResult
                    passwordDialog = false
                    if (exam != null && passwordValue.isNotBlank()) {
                        launchExam(exam, asResult, passwordValue.trim())
                    } else {
                        context.toast("请输入考试密码")
                    }
                }) { Text("确认") }
            },
            dismissButton = { TextButton(onClick = { passwordDialog = false }) { Text("取消") } }
        )
    }
}

private fun examTag(status: String): Triple<String, Color, Color> = when (status) {
    "IN_PROGRESS", "STARTED" -> Triple("作答中", Tokens.Primary, Tokens.PrimarySoft)
    "GRADED" -> Triple("已出分", Tokens.Success, Tokens.SuccessSoft)
    "SUBMITTED", "GRADING" -> Triple("已交卷", Tokens.Warning, Tokens.WarningSoft)
    "ABSENT" -> Triple("缺考", Tokens.Danger, Tokens.DangerSoft)
    "EXPIRED" -> Triple("已过期", Tokens.TextSecondary, Tokens.SurfaceAlt)
    else -> Triple(examStatusText(status), Tokens.TextSecondary, Tokens.SurfaceAlt)
}

@Composable
private fun ExamCard(exam: ExamSummary, onStart: () -> Unit, onResult: () -> Unit) {
    val (tagText, tagFg, tagBg) = examTag(exam.attemptStatus)
    SectionCard(Modifier.padding(vertical = 6.dp)) {
        if (!exam.coverUrl.isNullOrBlank()) {
            coil.compose.AsyncImage(
                model = exam.coverUrl,
                contentDescription = null,
                modifier = Modifier.fillMaxWidth().height(130.dp).clip(RoundedCornerShape(10.dp)),
                contentScale = androidx.compose.ui.layout.ContentScale.Crop
            )
            Spacer(Modifier.height(10.dp))
        }
        Row(verticalAlignment = Alignment.Top) {
            Column(Modifier.weight(1f)) {
                Text(
                    exam.name,
                    fontSize = 17.sp,
                    fontWeight = FontWeight.SemiBold,
                    color = Tokens.TextPrimary,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis
                )
                Spacer(Modifier.height(4.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(exam.paperName ?: "未命名试卷", fontSize = 13.sp, color = Tokens.TextSecondary)
                    exam.displayPrice?.let {
                        Text(" · ￥${Formatters.scoreText(it)}", fontSize = 13.sp, color = Tokens.Danger, fontWeight = FontWeight.Medium)
                    }
                }
                if (!exam.intro.isNullOrBlank()) {
                    Spacer(Modifier.height(4.dp))
                    Text(exam.intro, fontSize = 12.sp, color = Tokens.TextSecondary, maxLines = 2, overflow = TextOverflow.Ellipsis)
                }
            }
            Spacer(Modifier.width(8.dp))
            TagPill(tagText, tagFg, tagBg)
        }
        Spacer(Modifier.height(10.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(14.dp), modifier = Modifier.fillMaxWidth()) {
            MiniMeta("开始", formatDateTime(exam.startTime))
            MiniMeta("结束", formatDateTime(exam.endTime))
            MiniMeta("时长", "${(exam.durationSeconds / 60.0).let { Math.round(it) }} 分钟")
            exam.totalScore?.let { MiniMeta("总分", Formatters.scoreText(it)) }
            exam.score?.let { MiniMeta("成绩", Formatters.scoreText(it), Tokens.Primary) }
        }
        Spacer(Modifier.height(12.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            if (canStartExam(exam.attemptStatus)) {
                GradientMiniButton("开始/继续作答", onClick = onStart)
            }
            if (exam.attemptStatus in listOf("SUBMITTED", "GRADED")) {
                OutlineMiniButton("查看成绩", onClick = onResult)
            }
        }
    }
}

@Composable
private fun MiniMeta(label: String, value: String, valueColor: Color = Tokens.TextSecondary) {
    Column {
        Text(label, fontSize = 10.sp, color = Tokens.TextTertiary)
        Text(value, fontSize = 12.sp, color = valueColor, fontWeight = FontWeight.Medium)
    }
}

@Composable
private fun GradientMiniButton(text: String, onClick: () -> Unit) {
    Box(
        Modifier
            .clip(RoundedCornerShape(12.dp))
            .background(Tokens.PrimaryGradient)
            .clickable(onClick = onClick)
            .padding(horizontal = 16.dp, vertical = 9.dp)
    ) {
        Text(text, color = Color.White, fontSize = 13.sp, fontWeight = FontWeight.Medium)
    }
}

@Composable
private fun OutlineMiniButton(text: String, onClick: () -> Unit) {
    Box(
        Modifier
            .clip(RoundedCornerShape(12.dp))
            .background(Tokens.PrimarySoft)
            .clickable(onClick = onClick)
            .padding(horizontal = 16.dp, vertical = 9.dp)
    ) {
        Text(text, color = Tokens.Primary, fontSize = 13.sp, fontWeight = FontWeight.Medium)
    }
}

private fun accessModeText(mode: String?): String = when (mode) {
    "PAID" -> "付费考试"
    "PASSWORD" -> "密码考试"
    "VIP" -> "VIP 考试"
    "POINTS" -> "积分考试"
    "QRCODE" -> "扫码考试"
    "ORG_POSITION" -> "部门考试"
    "REGISTER" -> "报名考试"
    "APPROVAL" -> "申报审核"
    "CLASS" -> "班级考试"
    "FIXED" -> "固定人群"
    else -> mode ?: "开放考试"
}

private fun openConditionText(exam: OpenExamSummary): String = when (exam.accessMode) {
    "REGISTER" -> "请先报名"
    "APPROVAL" -> "审核中"
    else -> accessModeText(exam.accessMode)
}

@Composable
private fun OpenExamCard(exam: OpenExamSummary, registration: () -> Unit) {
    val (label, fg, bg) = when (exam.eligibility) {
        "READY_TO_START" -> Triple("可开始", Tokens.Success, Tokens.SuccessSoft)
        "NEED_PAYMENT" -> Triple("待缴费", Tokens.Warning, Tokens.WarningSoft)
        else -> Triple("需条件", Tokens.TextSecondary, Tokens.SurfaceAlt)
    }
    SectionCard(Modifier.padding(vertical = 6.dp)) {
        Row(verticalAlignment = Alignment.Top) {
            Column(Modifier.weight(1f)) {
                Text(exam.name, fontSize = 17.sp, fontWeight = FontWeight.SemiBold)
                Spacer(Modifier.height(4.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(accessModeText(exam.accessMode), fontSize = 13.sp, color = Tokens.TextSecondary)
                    exam.price?.takeIf { it > 0 }?.let {
                        Text(" / ￥${Formatters.scoreText(it)}", fontSize = 13.sp, color = Tokens.Danger, fontWeight = FontWeight.Medium)
                    }
                }
            }
            Spacer(Modifier.width(8.dp))
            TagPill(label, fg, bg)
        }
        Spacer(Modifier.height(10.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(14.dp), modifier = Modifier.fillMaxWidth()) {
            MiniMeta("开始", formatDateTime(exam.startTime))
            MiniMeta("结束", formatDateTime(exam.endTime))
            MiniMeta("时长", "${Math.round(exam.durationSeconds / 60.0)} 分钟")
            exam.totalScore?.let { MiniMeta("总分", Formatters.scoreText(it)) }
        }
        Spacer(Modifier.height(12.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
            if (exam.accessMode == "REGISTER" || exam.accessMode == "APPROVAL") {
                OutlineMiniButton("去报名", onClick = registration)
            }
            when {
                exam.eligibility == "NEED_PAYMENT" -> GradientMiniButton("缴费进入", onClick = registration)
                exam.eligibility == "READY_TO_START" -> GradientMiniButton("开始作答", onClick = registration)
                exam.accessMode != "REGISTER" && exam.accessMode != "APPROVAL" ->
                    TagPill(openConditionText(exam), Tokens.Warning, Tokens.WarningSoft)
            }
        }
    }
}

// ============================ 作答页 ============================

@Composable
fun ExamTakingScreen(
    repository: CandidateRepository,
    examId: String,
    nav: AppNav,
    deviceId: String = "",
    user: User? = null
) {
    val context = LocalContext.current
    val userName = user?.realName?.takeIf { it.isNotBlank() } ?: user?.username.orEmpty()
    val vm: ExamTakingViewModel = viewModel(
        key = "taking-$examId",
        factory = viewModelFactory { initializer { ExamTakingViewModel(repository, examId, deviceId, userName) } }
    )
    val state by vm.state.collectAsState()
    val units by vm.units.collectAsState()
    val currentIndex by vm.currentIndex.collectAsState()
    val remaining by vm.remainingSeconds.collectAsState()
    val answers by vm.answers.collectAsState()
    val saveStatus by vm.saveStatus.collectAsState()
    val submitting by vm.submitting.collectAsState()
    val locked by vm.locked.collectAsState()
    val lockRemaining by vm.lockRemaining.collectAsState()
    val warningText by vm.warningText.collectAsState()
    var showSheet by remember { mutableStateOf(false) }
    var showSubmit by remember { mutableStateOf(false) }

    val antiCheat = (state as? UiState.Success)?.data?.antiCheat
    val isFullscreenRequired = antiCheat?.fullscreenRequired == true
    var isFullscreen by remember { mutableStateOf(false) }
    LaunchedEffect(isFullscreenRequired) {
        if (!isFullscreenRequired) isFullscreen = true
    }
    val view = LocalView.current
    val activity = remember(view) { view.context.findActivity() }

    fun enterFullscreen() {
        val win = activity?.window
        if (win != null) {
            WindowCompat.setDecorFitsSystemWindows(win, false)
            WindowInsetsControllerCompat(win, view).apply {
                hide(WindowInsetsCompat.Type.systemBars())
                systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            }
        }
        isFullscreen = true
    }

    DisposableEffect(Unit) {
        onDispose {
            val win = activity?.window
            if (win != null) {
                WindowCompat.setDecorFitsSystemWindows(win, true)
                WindowInsetsControllerCompat(win, view).show(WindowInsetsCompat.Type.systemBars())
            }
        }
    }

    LaunchedEffect(Unit) { vm.load() }

    LaunchedEffect(Unit) {
        vm.uiEvents.collect { e ->
            when (e) {
                is ExamEvent.Toast -> context.toast(e.message)
                ExamEvent.ConfirmSubmit -> showSubmit = true
                is ExamEvent.Submitted -> {
                    context.toast(if (e.auto) "时间到，已自动交卷" else "交卷成功")
                    nav.result(e.attemptId)
                }
                is ExamEvent.NavigateResult -> nav.result(e.attemptId)
            }
        }
    }

    DisposableEffect(antiCheat?.blockCopyPaste) {
        val manager = context.getSystemService(Context.CLIPBOARD_SERVICE) as? android.content.ClipboardManager
        val listener = android.content.ClipboardManager.OnPrimaryClipChangedListener {
            if (antiCheat?.blockCopyPaste == true) {
                vm.reportEvent("COPY", "clipboard-changed")
            }
        }
        if (antiCheat?.blockCopyPaste == true) manager?.addPrimaryClipChangedListener(listener)
        onDispose { manager?.removePrimaryClipChangedListener(listener) }
    }

    val lifecycleOwner = LocalLifecycleOwner.current
    DisposableEffect(lifecycleOwner) {
        val observer = LifecycleEventObserver { _, event ->
            when (event) {
                Lifecycle.Event.ON_STOP -> vm.reportEvent("APP_SWITCH", "onStop")
                Lifecycle.Event.ON_START -> vm.reportEvent("FOCUS", "onStart")
                else -> Unit
            }
        }
        lifecycleOwner.lifecycle.addObserver(observer)
        onDispose { lifecycleOwner.lifecycle.removeObserver(observer) }
    }

    Box(Modifier.fillMaxSize()) {
        when (val s = state) {
            is UiState.Loading -> PageScaffold(title = "正在加载…", onBack = { nav.back() }) {
                LoadingState(Modifier.padding(it))
            }
            is UiState.Error -> PageScaffold(title = "在线作答", onBack = { nav.back() }) { padding ->
                Column(Modifier.padding(padding).padding(16.dp)) {
                    ErrorBanner(s.message)
                    Spacer(Modifier.height(12.dp))
                    SecondaryButton("重试", onClick = { vm.load() })
                }
            }
            is UiState.Success -> {
                val attempt = s.data
                val currentUnit = units.getOrNull(currentIndex)
                val current = currentUnit?.questions?.firstOrNull()
                val answeredCount = units.count { vm.unitAnswered(it) }
                val savedCount = units.count { unit ->
                    unit.questions.all { saveStatus[it.paperQuestionId] == "saved" }
                }
                val currentScore = currentUnit?.questions?.sumOf { it.score } ?: 0.0
                val progress = if (units.isEmpty()) 0 else (answeredCount * 100 / units.size)

                PageScaffold(
                    title = attempt.examName.ifBlank { "在线作答" },
                    onBack = {
                        nav.back()
                        context.toast("已自动保存，可稍后断线续考")
                    },
                    actions = { CountdownTimer(remaining, Modifier.padding(end = 16.dp)) }
                ) { padding ->
                    Column(Modifier.padding(padding).fillMaxSize()) {
                        Row(
                            Modifier.fillMaxWidth().background(Tokens.PrimarySoft).padding(horizontal = 16.dp, vertical = 8.dp),
                            horizontalArrangement = Arrangement.SpaceBetween
                        ) {
                            Text("第 ${currentIndex + 1} / ${units.size} 题", fontSize = 12.sp, color = Color(0xFF315A7D))
                            Text("已答 $answeredCount · 已保存 $savedCount", fontSize = 12.sp, color = Color(0xFF315A7D))
                            Text("${Formatters.scoreText(currentScore)} 分", fontSize = 12.sp, color = Color(0xFF315A7D))
                        }
                        Box(Modifier.fillMaxWidth().height(3.dp).background(Tokens.Border)) {
                            Box(
                                Modifier.fillMaxHeight().fillMaxWidth(progress / 100f)
                                    .background(Tokens.PrimaryGradient)
                            )
                        }

                        if (currentUnit != null) {
                            Column(
                                Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(16.dp)
                                    .pointerInput(antiCheat?.blockContextMenu, antiCheat?.blockCopyPaste) {
                                        if (antiCheat?.blockContextMenu == true || antiCheat?.blockCopyPaste == true) {
                                            detectTapGestures(onLongPress = {
                                                vm.reportEvent("CONTEXT_MENU", "long-press")
                                            })
                                        }
                                    }
                            ) {
                                val group = currentUnit.group
                                if (group != null) {
                                    CompositeQuestionView(
                                        number = currentIndex + 1,
                                        group = group,
                                        questions = currentUnit.questions,
                                        answers = answers,
                                        saveStatus = saveStatus,
                                        onUpdate = { question, json, text -> vm.updateInteraction(question, json, text) }
                                    )
                                } else if (current != null) {
                                    SingleQuestionCard(vm, current, answers[current.paperQuestionId] ?: LocalAnswer(), saveStatus)
                                }
                            }
                        }

                        Row(
                            Modifier.fillMaxWidth().background(Tokens.Surface).padding(12.dp),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            SecondaryButton("上一题", onClick = { vm.jumpTo(currentIndex - 1) }, enabled = currentIndex > 0)
                            SecondaryButton("答题卡", onClick = { showSheet = true })
                            if (currentIndex < units.size - 1) {
                                Button(
                                    onClick = { vm.jumpTo(currentIndex + 1) },
                                    shape = RoundedCornerShape(999.dp),
                                    colors = ButtonDefaults.buttonColors(containerColor = Tokens.Primary)
                                ) { Text("下一题") }
                            } else {
                                Button(
                                    onClick = { vm.askSubmit() },
                                    enabled = !submitting,
                                    shape = RoundedCornerShape(999.dp),
                                    colors = ButtonDefaults.buttonColors(containerColor = Tokens.Success)
                                ) { Text("交卷") }
                            }
                        }
                    }
                }

                if (showSheet) {
                    AnswerSheetDialog(
                        units = units,
                        currentIndex = currentIndex,
                        answered = { vm.unitAnswered(it) },
                        flagged = { unit -> unit.questions.any { answers[it.paperQuestionId]?.flagged == true } },
                        onJump = { vm.jumpTo(it); showSheet = false },
                        onSubmit = { showSheet = false; vm.askSubmit() },
                        onDismiss = { showSheet = false }
                    )
                }
                if (showSubmit) {
                    AlertDialog(
                        onDismissRequest = { showSubmit = false },
                        title = { Text("交卷确认") },
                        text = { Text("交卷后不可再修改答案，确认交卷？") },
                        confirmButton = { TextButton(onClick = { showSubmit = false; vm.submit(false) }) { Text("确认交卷") } },
                        dismissButton = { TextButton(onClick = { showSubmit = false }) { Text("再检查一下") } }
                    )
                }
            }
            else -> Unit
        }

        if ((state as? UiState.Success)?.data?.antiCheat?.watermark == true) {
            Watermark("${vm.displayName} · ${vm.deviceTail} · ${Formatters.epochToDate(System.currentTimeMillis().toString())}")
        }

        if (warningText.isNotBlank()) {
            Box(
                Modifier
                    .fillMaxWidth()
                    .padding(top = 52.dp)
                    .background(Color(0xFFFFF7ED))
                    .padding(horizontal = 16.dp, vertical = 8.dp)
            ) {
                Text(warningText, fontSize = 13.sp, color = Color(0xFFB45309))
            }
        }

        if (isFullscreenRequired && !isFullscreen) {
            AntiOverlay(
                title = "请进入全屏继续考试",
                desc = "考试要求全屏作答，退出全屏会被记录并计入风险。",
                buttonText = "进入全屏",
                onButton = ::enterFullscreen
            )
        }

        if (locked) {
            AntiOverlay(
                title = "作答已锁定",
                desc = "检测到异常行为，请在 $lockRemaining 秒后继续；如有疑问请联系监考老师。",
                buttonText = null,
                onButton = {}
            )
        }
    }
}

private fun Context.findActivity(): Activity? {
    var context = this
    while (context is ContextWrapper) {
        if (context is Activity) return context
        context = context.baseContext
    }
    return null
}

@Composable
private fun AntiOverlay(title: String, desc: String, buttonText: String?, onButton: () -> Unit) {
    Box(
        Modifier
            .fillMaxSize()
            .background(Color(0x9E0F172A))
            .padding(24.dp),
        contentAlignment = Alignment.Center
    ) {
        SectionCard(Modifier.fillMaxWidth()) {
            Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
                Text(title, fontSize = 18.sp, fontWeight = FontWeight.Bold, color = Tokens.TextPrimary)
                Spacer(Modifier.height(10.dp))
                Text(desc, fontSize = 14.sp, color = Tokens.TextSecondary, lineHeight = 22.sp)
                if (buttonText != null) {
                    Spacer(Modifier.height(18.dp))
                    PrimaryButton(buttonText, onClick = onButton)
                }
            }
        }
    }
}

@Composable
private fun Watermark(text: String) {
    val paint = remember {
        android.graphics.Paint().apply {
            isAntiAlias = true
            color = android.graphics.Color.argb(18, 31, 95, 153)
            textSize = 36f
        }
    }
    Canvas(Modifier.fillMaxSize()) {
        rotate(-18f, pivot = center) {
            var y = -size.height
            var row = 0
            while (y < size.height * 2) {
                var x = -size.width + (row % 2) * 120f
                while (x < size.width * 2) {
                    drawContext.canvas.nativeCanvas.drawText(text, x, y, paint)
                    x += 520f
                }
                y += 220f
                row += 1
            }
        }
    }
}

@Composable
private fun SingleQuestionCard(
    vm: ExamTakingViewModel,
    question: Question,
    answer: LocalAnswer,
    saveStatus: Map<String, String>
) {
    val type = question.type.ifBlank { question.typeCode.orEmpty() }
    val status = saveStatus[question.paperQuestionId] ?: "pending"
    val statusText = when (status) {
        "saving" -> "保存中"; "saved" -> "已保存"; "error" -> "保存失败"; else -> "待保存"
    }
    val statusColor = when (status) {
        "saved" -> Tokens.Success; "error" -> Tokens.Danger; else -> Tokens.TextTertiary
    }
    SectionCard {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text("第 ${question.sortNo.takeIf { it > 0 } ?: 1} 题", fontSize = 15.sp, fontWeight = FontWeight.Bold)
            Spacer(Modifier.width(8.dp))
            TagPill(typeText(type), Tokens.typeColor(type).first, Tokens.typeColor(type).second)
            Spacer(Modifier.weight(1f))
            Text(statusText, fontSize = 11.sp, color = statusColor)
            Spacer(Modifier.width(8.dp))
            Box(
                Modifier
                    .clip(RoundedCornerShape(999.dp))
                    .background(if (answer.flagged) Tokens.WarningSoft else Tokens.SurfaceAlt)
                    .clickable { vm.toggleFlag(question) }
                    .padding(horizontal = 10.dp, vertical = 3.dp)
            ) {
                Text(
                    "标记",
                    fontSize = 12.sp,
                    color = if (answer.flagged) Tokens.Warning else Tokens.TextSecondary
                )
            }
        }
        Spacer(Modifier.height(14.dp))
        RichContentView(question.stem, fontSizeSp = 16)
        Spacer(Modifier.height(16.dp))

        when {
            vm.isAdvancedType(type) -> QuestionInteraction(
                question = question,
                answerJson = answer.answerJson,
                answerText = answer.answerText,
                onChange = { json, text -> vm.updateInteraction(question, json, text) }
            )
            isChoice(type) -> question.options.forEach { option ->
                val selected = vm.isSelected(question, option.key)
                Row(
                    Modifier
                        .fillMaxWidth()
                        .padding(vertical = 5.dp)
                        .clip(RoundedCornerShape(8.dp))
                        .background(if (selected) Tokens.PrimarySoft else Tokens.Surface)
                        .clickable { vm.choose(question, option.key) }
                        .padding(12.dp),
                    verticalAlignment = Alignment.Top
                ) {
                    Box(
                        Modifier.size(24.dp).clip(RoundedCornerShape(12.dp))
                            .background(if (selected) Tokens.Primary else Tokens.SurfaceAlt),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(option.key, fontSize = 12.sp, color = if (selected) Color.White else Tokens.TextPrimary)
                    }
                    Spacer(Modifier.width(10.dp))
                    HtmlText(option.text.ifBlank { option.content.orEmpty() }, fontSizeSp = 15)
                }
            }
            type == "FILL" -> {
                QuestionFillInputs(vm, question, answer)
            }
            else -> {
                OutlinedTextField(
                    value = answer.answerText,
                    onValueChange = { vm.updateEssay(question, it) },
                    placeholder = { Text("请输入作答内容", fontSize = 13.sp) },
                    minLines = 6,
                    modifier = Modifier.fillMaxWidth(),
                    colors = OutlinedTextFieldDefaults.colors(
                        focusedBorderColor = Tokens.Primary,
                        unfocusedBorderColor = Tokens.Border
                    )
                )
            }
        }
    }
}

@Composable
private fun QuestionFillInputs(vm: ExamTakingViewModel, question: Question, answer: LocalAnswer) {
    val values = runCatching {
        (AppJson.parseToJsonElement(answer.answerJson ?: "[]") as? JsonArray)
            ?.mapNotNull { (it as? JsonPrimitive)?.content }
            .orEmpty()
    }.getOrDefault(emptyList())
    val blanks = question.blanks.coerceAtLeast(1)
    List(blanks) { index ->
        OutlinedTextField(
            value = values.getOrElse(index) { "" },
            onValueChange = { vm.updateFill(question, index, it) },
            label = { Text("第 ${index + 1} 空", fontSize = 12.sp) },
            singleLine = true,
            modifier = Modifier.fillMaxWidth().padding(bottom = 10.dp),
            colors = OutlinedTextFieldDefaults.colors(focusedBorderColor = Tokens.Primary, unfocusedBorderColor = Tokens.Border)
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun AnswerSheetDialog(
    units: List<QuestionUnit>,
    currentIndex: Int,
    answered: (QuestionUnit) -> Boolean,
    flagged: (QuestionUnit) -> Boolean,
    onJump: (Int) -> Unit,
    onSubmit: () -> Unit,
    onDismiss: () -> Unit
) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        containerColor = Tokens.Surface,
        shape = RoundedCornerShape(topStart = 20.dp, topEnd = 20.dp)
    ) {
        Column(Modifier.fillMaxWidth().padding(horizontal = 16.dp).padding(bottom = 24.dp)) {
            Text("答题卡", fontSize = 18.sp, fontWeight = FontWeight.SemiBold)
            Spacer(Modifier.height(14.dp))
            LazyVerticalGrid(
                columns = GridCells.Fixed(5),
                modifier = Modifier.heightIn(max = 320.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                items(units.size) { index ->
                    val unit = units[index]
                    val bg = if (answered(unit)) Tokens.PrimarySoft else Tokens.Surface
                    val border = when {
                        index == currentIndex -> Tokens.Primary
                        flagged(unit) -> Tokens.Warning
                        else -> Tokens.Border
                    }
                    Box(
                        Modifier
                            .height(42.dp)
                            .clip(RoundedCornerShape(8.dp))
                            .background(bg)
                            .border(1.dp, border, RoundedCornerShape(8.dp))
                            .clickable { onJump(index) },
                        contentAlignment = Alignment.Center
                    ) {
                        Text(
                            "${index + 1}",
                            fontSize = 14.sp,
                            color = if (index == currentIndex) Tokens.Primary else Tokens.TextPrimary,
                            fontWeight = if (index == currentIndex) FontWeight.Bold else FontWeight.Normal
                        )
                    }
                }
            }
            Spacer(Modifier.height(18.dp))
            PrimaryButton("交卷", onClick = onSubmit)
        }
    }
}

// ============================ 成绩页 ============================

@Composable
fun ResultScreen(repository: CandidateRepository, attemptId: String, nav: AppNav) {
    val controller = rememberRemote(attemptId) { repository.result(attemptId) }
    var showAppeal by remember { mutableStateOf(false) }
    val context = LocalContext.current
    PageScaffold(
        title = "考试成绩",
        onBack = { nav.home() },
        navText = "返回"
    ) { padding ->
        AsyncContent(controller.state, onRetry = { controller.reload() }) { result: SubmitResult ->
            Column(
                Modifier.padding(padding).fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp)
            ) {
                val total = (result.objectiveTotal + result.subjectiveTotal).coerceAtLeast(0.0)
                val fraction = if (total <= 0) 0f else (result.totalScore / total).toFloat().coerceIn(0f, 1f)
                SectionCard {
                    Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
                        Spacer(Modifier.height(6.dp))
                        Box(contentAlignment = Alignment.Center) {
                            CircularProgressIndicator(
                                progress = { fraction },
                                modifier = Modifier.size(150.dp),
                                color = Color(0xFF2F80C8),
                                trackColor = Tokens.PrimarySoft,
                                strokeWidth = 11.dp
                            )
                            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                Text(Formatters.scoreText(result.totalScore), fontSize = 46.sp, fontWeight = FontWeight.Bold, color = Tokens.PrimaryDark)
                                Text("总分", fontSize = 12.sp, color = Tokens.TextSecondary)
                            }
                        }
                        Spacer(Modifier.height(12.dp))
                        when (result.isPassed) {
                            true -> Text("考试通过", fontSize = 18.sp, fontWeight = FontWeight.Bold, color = Tokens.PrimaryDark)
                            false -> Text("未通过", fontSize = 18.sp, fontWeight = FontWeight.Bold, color = Tokens.PrimaryDark)
                            null -> Text("待主观题阅卷", fontSize = 18.sp, fontWeight = FontWeight.Bold, color = Tokens.PrimaryDark)
                        }
                        Spacer(Modifier.height(6.dp))
                        Text("满分 ${Formatters.scoreText(total)}", fontSize = 12.sp, color = Tokens.TextTertiary)
                        Spacer(Modifier.height(14.dp))
                    }
                    DividerLine()
                    Spacer(Modifier.height(10.dp))
                    KeyValueRow("客观题", "${Formatters.scoreText(result.objectiveScore)} / ${Formatters.scoreText(result.objectiveTotal)}")
                    KeyValueRow("主观题", "${Formatters.scoreText(result.subjectiveScore)} / ${Formatters.scoreText(result.subjectiveTotal)}")
                    KeyValueRow("正确", "${result.correctCount}")
                    KeyValueRow("错误", "${result.wrongCount}")
                    KeyValueRow("待阅卷", "${result.pendingCount}")
                    KeyValueRow("交卷方式", if (result.auto) "自动交卷" else "手动交卷")
                    KeyValueRow("交卷时间", result.submittedAt?.replace("T", " ")?.take(19) ?: "-")
                }
                Spacer(Modifier.height(14.dp))
                PrimaryButton("查看答题详情", onClick = { nav.review(attemptId) })
                Spacer(Modifier.height(10.dp))
                OutlineMiniButton("成绩申诉", onClick = { showAppeal = true })
                Spacer(Modifier.height(18.dp))
                Text(
                    "成绩以学校最终发布为准；如有疑问请联系考务老师。",
                    fontSize = 12.sp,
                    color = Tokens.TextSecondary,
                    modifier = Modifier.fillMaxWidth()
                )
            }
        }
    }
    AppealDialog(
        visible = showAppeal,
        repository = repository,
        onDismiss = { showAppeal = false },
        onSubmitted = { context.toast("申诉已提交，请等待处理") },
        examId = ((controller.state as? UiState.Success)?.data)?.examId,
        attemptId = ((controller.state as? UiState.Success)?.data)?.attemptId,
        titleText = "成绩申诉（整场考试）"
    )
}

// ============================ 解析页 ============================

@Composable
fun ReviewScreen(repository: CandidateRepository, attemptId: String, nav: AppNav) {
    val controller = rememberRemote(attemptId) { repository.review(attemptId) }
    val context = LocalContext.current
    var appealVisible by remember { mutableStateOf(false) }
    var appealItem by remember { mutableStateOf<ReviewQuestion?>(null) }
    var appealIndex by remember { mutableIntStateOf(0) }
    PageScaffold(title = "答题详情", onBack = { nav.back() }) { padding ->
        AsyncContent(controller.state, onRetry = { controller.reload() }) { review: ReviewView ->
            if (!review.allowed) {
                Column(Modifier.padding(padding).padding(16.dp)) {
                    Box(
                        Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                            .background(Tokens.WarningSoft).padding(14.dp)
                    ) {
                        Text(policyText(review.policy), fontSize = 13.sp, color = Tokens.Warning)
                    }
                }
                return@AsyncContent
            }
            Column(
                Modifier.padding(padding).fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp)
            ) {
                SectionCard {
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        Text("共 ${review.questions.size} 题", fontSize = 13.sp, color = Tokens.TextSecondary)
                        Text("得分 ${Formatters.scoreText(review.score?.totalScore)}", fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = Tokens.Primary)
                    }
                }
                Spacer(Modifier.height(12.dp))
                review.questions.forEachIndexed { index, item ->
                    val type = item.interactionType ?: item.typeCode.orEmpty()
                    SectionCard(Modifier.padding(bottom = 10.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text("第 ${index + 1} 题", fontSize = 15.sp, fontWeight = FontWeight.Bold)
                            Spacer(Modifier.width(8.dp))
                            TagPill(typeText(type), Tokens.Primary, Tokens.PrimarySoft)
                            Spacer(Modifier.width(6.dp))
                            when (item.correct) {
                                true -> TagPill("正确", Tokens.Success, Tokens.SuccessSoft)
                                false -> TagPill("错误", Tokens.Danger, Tokens.DangerSoft)
                                null -> TagPill("待阅卷", Tokens.Warning, Tokens.WarningSoft)
                            }
                            Spacer(Modifier.weight(1f))
                            Text("${Formatters.scoreText(item.score)} 分", fontSize = 12.sp, color = Tokens.TextSecondary)
                        }
                        Spacer(Modifier.height(6.dp))
                        SmallAction("对该题申诉", color = Tokens.Warning) {
                            appealItem = item
                            appealIndex = index
                            appealVisible = true
                        }
                        val prev = review.questions.getOrNull(index - 1)
                        if (!item.group?.material.isNullOrBlank() &&
                            (prev == null || prev.group?.groupNo != item.group?.groupNo)
                        ) {
                            Spacer(Modifier.height(10.dp))
                            Column(
                                Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                                    .background(Color(0xFFF8FAFC)).padding(12.dp)
                            ) {
                                Text(item.group?.title.orEmpty(), fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                                Spacer(Modifier.height(6.dp))
                                RichContentView(item.group?.material, fontSizeSp = 15)
                            }
                        }
                        Spacer(Modifier.height(10.dp))
                        RichContentView(item.stem, fontSizeSp = 15)
                        if (item.options.isNotEmpty()) {
                            Spacer(Modifier.height(8.dp))
                            item.options.forEach { option ->
                                Row(Modifier.padding(vertical = 2.dp)) {
                                    Text(option.key, fontWeight = FontWeight.Bold, fontSize = 14.sp, color = Tokens.Primary)
                                    Spacer(Modifier.width(8.dp))
                                    HtmlText(option.text.ifBlank { option.content.orEmpty() }, fontSizeSp = 14)
                                }
                            }
                        }
                        val formatQuestion = Question(
                            paperQuestionId = item.paperQuestionId,
                            questionId = item.questionId,
                            type = type,
                            typeCode = item.typeCode,
                            interactionType = item.interactionType,
                            interaction = item.interaction,
                            group = item.group
                        )
                        val items = interactionItems(formatQuestion)
                        val imageUrl = interactionOf(formatQuestion)?.str("imageUrl")
                        if (!imageUrl.isNullOrBlank()) {
                            Spacer(Modifier.height(10.dp))
                            coil.compose.AsyncImage(
                                model = imageUrl,
                                contentDescription = "题目图片",
                                modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp)),
                                contentScale = androidx.compose.ui.layout.ContentScale.FillWidth
                            )
                        } else if (items.isNotEmpty()) {
                            Spacer(Modifier.height(8.dp))
                            items.forEach { entry ->
                                Row(Modifier.padding(vertical = 2.dp)) {
                                    Text(entry.key, fontWeight = FontWeight.Bold, fontSize = 13.sp, color = Tokens.Primary)
                                    Spacer(Modifier.width(8.dp))
                                    HtmlText(entry.content, fontSizeSp = 13)
                                }
                            }
                        }
                        DividerLine()
                        Spacer(Modifier.height(8.dp))
                        AnswerRow("我的答案", formatInteractionAnswer(formatQuestion, item.myAnswerJson).ifBlank { "未作答" })
                        if (item.expected.isNotEmpty()) {
                            val expectedText = item.expected.joinToString(" / ") { value ->
                                formatInteractionAnswer(formatQuestion, JsonPrimitive(value).toString()).ifBlank { value }
                            }
                            AnswerRow("正确答案", expectedText, Tokens.Success)
                        }
                        if (!item.analysis.isNullOrBlank()) {
                            Spacer(Modifier.height(8.dp))
                            Box(
                                Modifier.fillMaxWidth().clip(RoundedCornerShape(8.dp))
                                    .background(Tokens.SurfaceAlt).padding(10.dp)
                            ) {
                                Column {
                                    Text("解析", fontSize = 12.sp, color = Tokens.TextSecondary)
                                    Spacer(Modifier.height(4.dp))
                                    RichContentView(item.analysis, fontSizeSp = 13)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    val currentAppeal = appealItem
    AppealDialog(
        visible = appealVisible,
        repository = repository,
        onDismiss = { appealVisible = false },
        onSubmitted = { context.toast("申诉已提交，请等待处理") },
        examId = ((controller.state as? UiState.Success)?.data)?.examId,
        attemptId = ((controller.state as? UiState.Success)?.data)?.attemptId,
        paperQuestionId = currentAppeal?.paperQuestionId,
        questionId = currentAppeal?.questionId,
        titleText = "成绩申诉（单题）",
        questionLabel = "第 ${appealIndex + 1} 题"
    )
}

@Composable
private fun AnswerRow(label: String, value: String, valueColor: Color = Tokens.TextPrimary) {
    Row(Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
        Text(label, fontSize = 13.sp, color = Tokens.TextSecondary, modifier = Modifier.width(72.dp))
        Text(value, fontSize = 13.sp, color = valueColor)
    }
}

private fun policyText(policy: String?): String = when (policy) {
    "NEVER" -> "本场考试不展示答题详情"
    "AFTER_PUBLISH" -> "成绩发布后可查看答题详情"
    "AFTER_END" -> "考试结束后可查看答题详情"
    else -> "暂不可查看答题详情"
}
