package com.example.exammobile.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.KeyboardArrowRight
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.exammobile.core.model.AppJson
import com.example.exammobile.core.model.PracticeAnswerRequest
import com.example.exammobile.core.model.PracticeRecord
import com.example.exammobile.core.model.PracticeSet
import com.example.exammobile.core.model.PracticeStatistics
import com.example.exammobile.core.model.PracticeVerdict
import com.example.exammobile.core.model.Question
import com.example.exammobile.core.model.WrongQuestion
import com.example.exammobile.core.util.Formatters
import com.example.exammobile.core.util.UiState
import com.example.exammobile.data.CandidateRepository
import com.example.exammobile.ui.components.*
import com.example.exammobile.ui.navigation.AppNav
import com.example.exammobile.ui.theme.Tokens
import com.example.exammobile.ui.util.*
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.intOrNull

@Composable
fun PracticeListScreen(repository: CandidateRepository, nav: AppNav) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var reload by remember { mutableIntStateOf(0) }
    var keyword by remember { mutableStateOf("") }
    var passwordDialog by remember { mutableStateOf(false) }
    var passwordValue by remember { mutableStateOf("") }
    var pendingSet by remember { mutableStateOf<PracticeSet?>(null) }
    var pointsConfirm by remember { mutableStateOf<PracticeSet?>(null) }
    val setsController = rememberRemote("sets-$reload") { repository.practiceSets() }

    fun start(set: PracticeSet, password: String? = null) {
        scope.launch {
            runCatching { repository.practiceStart(set.id, password) }
                .onSuccess { record ->
                    val recordId = record.recordId.ifBlank { record.setId }
                    if (recordId.isBlank()) {
                        context.toast("未能获取练习记录，请重试")
                    } else {
                        context.toast("已进入练习")
                        nav.practiceTaking(recordId)
                    }
                }
                .onFailure { context.toast(it.userMessage()) }
        }
    }

    fun open(set: PracticeSet) {
        val mode = set.accessMode?.uppercase() ?: "NORMAL"
        val reason = set.lockReason.orEmpty()
        if (!set.unlocked) {
            when {
                mode == "PASSWORD" -> {
                    pendingSet = set
                    passwordValue = ""
                    passwordDialog = true
                }
                mode == "PAID" || reason.contains("购买") -> {
                    context.toast(reason.ifBlank { "请先购买该练习" })
                    nav.memberOrder("PRACTICE", set.id)
                }
                mode == "POINTS" || reason.contains("积分") -> {
                    context.toast(reason.ifBlank { "积分不足，请先获取积分" })
                    nav.points()
                }
                mode == "VIP" || reason.contains("会员") -> {
                    context.toast(reason.ifBlank { "该练习需要会员等级" })
                    nav.member()
                }
                mode == "QRCODE" -> context.toast("请扫描老师提供的练习二维码进入")
                else -> context.toast(reason.ifBlank { "该练习需要先满足进入条件" })
            }
            return
        }
        if (mode == "POINTS") {
            pointsConfirm = set
            return
        }
        start(set)
    }

    PageScaffold(title = "在线练习", onBack = { nav.back() }, actions = {
        Text(
            "统计",
            color = Tokens.Primary,
            fontSize = 13.sp,
            fontWeight = FontWeight.Medium,
            modifier = Modifier.padding(end = 16.dp).clickable { nav.practiceStats() }
        )
    }) { padding ->
        Column(
            Modifier.padding(padding).fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = PagePadding, vertical = 10.dp)
        ) {
            SectionCard {
                OutlinedTextField(
                    value = keyword,
                    onValueChange = { keyword = it },
                    placeholder = { Text("搜索练习名称", fontSize = 13.sp) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(999.dp),
                    colors = OutlinedTextFieldDefaults.colors(
                        focusedBorderColor = Tokens.Primary,
                        unfocusedBorderColor = Tokens.Border,
                        unfocusedContainerColor = Tokens.SurfaceAlt.copy(alpha = 0.5f)
                    )
                )
            }
            Spacer(Modifier.height(12.dp))
            val sets = (setsController.state as? UiState.Success)?.data.orEmpty()
                .filter { keyword.isBlank() || it.name.contains(keyword.trim()) }
            when (val state = setsController.state) {
                is UiState.Loading, is UiState.Idle -> LoadingState()
                is UiState.Error -> {
                    ErrorBanner(state.message)
                    Spacer(Modifier.height(10.dp))
                    SecondaryButton("重试", onClick = { setsController.reload() })
                }
                is UiState.Success -> {
                    if (sets.isEmpty()) EmptyState("暂无练习")
                    sets.forEach { set -> PracticeSetCard(set) { open(set) } }
                }
            }
            Spacer(Modifier.height(20.dp))
        }
    }

    if (passwordDialog && pendingSet != null) {
        AlertDialog(
            onDismissRequest = { passwordDialog = false },
            title = { Text("请输入练习密码") },
            text = {
                OutlinedTextField(
                    value = passwordValue,
                    onValueChange = { passwordValue = it },
                    placeholder = { Text("请输入练习密码", fontSize = 13.sp) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
            },
            confirmButton = {
                TextButton(onClick = {
                    val target = pendingSet
                    passwordDialog = false
                    if (target != null) start(target, passwordValue.trim())
                }) { Text("确认") }
            },
            dismissButton = { TextButton(onClick = { passwordDialog = false }) { Text("取消") } }
        )
    }

    val confirmSet = pointsConfirm
    if (confirmSet != null) {
        AlertDialog(
            onDismissRequest = { pointsConfirm = null },
            title = { Text("积分兑换练习") },
            text = { Text("本次进入将消耗 ${confirmSet.pointsCost ?: 0} 积分，完成后还可获得练习奖励积分。是否继续？") },
            confirmButton = {
                TextButton(onClick = {
                    pointsConfirm = null
                    start(confirmSet)
                }) { Text("确认进入") }
            },
            dismissButton = { TextButton(onClick = { pointsConfirm = null }) { Text("取消") } }
        )
    }
}

private fun practiceModeText(mode: String?): String = when (mode?.uppercase()) {
    "FIXED" -> "固定题目"
    "RANDOM" -> "随机抽题"
    "SHUFFLE" -> "题目乱序"
    else -> "固定题目"
}

private fun practiceAccessText(mode: String?): String = when (mode?.uppercase()) {
    "NORMAL" -> "普通练习"
    "FIXED" -> "指定学员"
    "CLASS" -> "年级/班级"
    "PAID" -> "付费练习"
    "PASSWORD" -> "密码进入"
    "VIP" -> "会员专享"
    "POINTS" -> "积分兑换"
    "QRCODE" -> "扫码进入"
    else -> "普通练习"
}

@Composable
private fun PracticeSetCard(set: PracticeSet, onClick: () -> Unit) {
    SectionCard(Modifier.padding(vertical = 6.dp)) {
        Row(Modifier.clickable(onClick = onClick), verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(set.name, fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = Tokens.TextPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
                    Spacer(Modifier.width(8.dp))
                    TagPill(
                        if (set.unlocked) "开始练习" else (set.lockReason ?: "未开放"),
                        if (set.unlocked) Tokens.Success else Tokens.Warning,
                        if (set.unlocked) Tokens.SuccessSoft else Tokens.WarningSoft
                    )
                }
                Spacer(Modifier.height(6.dp))
                Text(set.description ?: "完成练习即可自动判分并收录错题", fontSize = 12.sp, color = Tokens.TextSecondary, maxLines = 2, overflow = TextOverflow.Ellipsis)
                Spacer(Modifier.height(7.dp))
                Row(
                    Modifier.horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Box(
                        Modifier.clip(RoundedCornerShape(10.dp)).background(Color(0xFFEEF6FF)).padding(horizontal = 8.dp, vertical = 1.dp)
                    ) { Text(practiceAccessText(set.accessMode), fontSize = 11.sp, color = Tokens.Primary) }
                    Text(practiceModeText(set.mode), fontSize = 11.sp, color = Tokens.TextSecondary)
                    Text("${set.questionCount} 题", fontSize = 11.sp, color = Tokens.TextSecondary)
                    set.durationSeconds?.takeIf { it > 0 }?.let {
                        Text("限时 ${Math.round(it / 60.0)} 分钟", fontSize = 11.sp, color = Tokens.TextSecondary)
                    }
                    set.pointsCost?.takeIf { it > 0 }?.let {
                        Text("需 $it 积分", fontSize = 11.sp, color = Tokens.Amber)
                    }
                    set.price?.takeIf { it > 0 }?.let {
                        Text("￥${Formatters.scoreText(it)}", fontSize = 11.sp, color = Tokens.Danger)
                    }
                }
            }
        }
    }
}

@Composable
fun PracticeStatsScreen(repository: CandidateRepository, nav: AppNav) {
    val controller = rememberRemote("practice-stats") { repository.practiceStatistics() }
    PageScaffold(title = "练习统计", onBack = { nav.back() }) { padding ->
        AsyncContent(controller.state, onRetry = { controller.reload() }) { stats: PracticeStatistics ->
            val summary = stats.summary
            val correctRate = summary?.correctRate ?: (stats.averageAccuracy * 100)
            val totalRecords = summary?.totalRecords ?: stats.totalRecords
            val totalAnswered = summary?.totalAnswered ?: stats.totalQuestions
            val wrongQuestions = summary?.wrongQuestions
                ?: (stats.totalQuestions - stats.correctQuestions).coerceAtLeast(0)
            Column(
                Modifier.padding(padding).fillMaxSize()
                    .verticalScroll(rememberScrollState()).padding(16.dp)
            ) {
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), modifier = Modifier.fillMaxWidth()) {
                    StatTile("正确率", "${correctRate.toInt()}%", Modifier.weight(1f), Tokens.Primary, Tokens.PrimarySoft)
                    StatTile("练习次数", "$totalRecords", Modifier.weight(1f), Tokens.Accent, Tokens.AccentSoft)
                    StatTile("答题数", "$totalAnswered", Modifier.weight(1f), Tokens.Success, Tokens.SuccessSoft)
                    StatTile("错题数", "$wrongQuestions", Modifier.weight(1f), Tokens.Danger, Tokens.DangerSoft)
                }
                SectionHeader(title = "最近趋势")
                SectionCard {
                    if (stats.trend.isEmpty()) EmptyState("暂无练习记录")
                    stats.trend.take(12).forEach { item ->
                        Row(Modifier.fillMaxWidth().padding(vertical = 6.dp), horizontalArrangement = Arrangement.SpaceBetween) {
                            Text((item.time ?: "-").replace("T", " ").take(16), fontSize = 13.sp, color = Tokens.TextSecondary)
                            Text("${item.correctRate ?: 0}%", fontSize = 13.sp, color = Tokens.Primary, fontWeight = FontWeight.SemiBold)
                        }
                    }
                }
                SectionHeader(title = "错题分布")
                SectionCard {
                    if (stats.wrongDistribution.isEmpty()) EmptyState("暂无错题分布")
                    stats.wrongDistribution.forEach { item ->
                        Row(Modifier.fillMaxWidth().padding(vertical = 6.dp), horizontalArrangement = Arrangement.SpaceBetween) {
                            Text(item.courseName ?: item.courseId ?: "-", fontSize = 13.sp, color = Tokens.TextSecondary)
                            Text("${item.wrongCount ?: 0} 题", fontSize = 13.sp, color = Tokens.Danger)
                        }
                    }
                }
                SectionHeader(title = "知识点薄弱项")
                SectionCard {
                    if (stats.weakPoints.isEmpty()) EmptyState("暂无明显薄弱项")
                    stats.weakPoints.forEach { item ->
                        Row(Modifier.fillMaxWidth().padding(vertical = 6.dp), horizontalArrangement = Arrangement.SpaceBetween) {
                            Text(item.kpName ?: item.kpId ?: "-", fontSize = 13.sp, color = Tokens.TextSecondary)
                            Text("${item.wrongCount ?: 0} 次", fontSize = 13.sp, color = Tokens.Warning)
                        }
                    }
                }
                if (stats.trend.isEmpty() && stats.wrongDistribution.isEmpty() && stats.weakPoints.isEmpty()) {
                    Spacer(Modifier.height(12.dp))
                    SectionCard {
                        KeyValueRow("累计做题", "${stats.totalQuestions}")
                        KeyValueRow("答对", "${stats.correctQuestions}")
                        KeyValueRow("答错", "${(stats.totalQuestions - stats.correctQuestions).coerceAtLeast(0)}")
                    }
                }
            }
        }
    }
}

@Composable
fun PracticeTakingScreen(repository: CandidateRepository, recordId: String, nav: AppNav) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var record by remember { mutableStateOf<PracticeRecord?>(null) }
    var loading by remember { mutableStateOf(true) }
    var error by remember { mutableStateOf<String?>(null) }
    var index by remember { mutableIntStateOf(0) }
    var selected by remember { mutableStateOf<List<String>>(emptyList()) }
    var fillInputs by remember { mutableStateOf<List<String>>(emptyList()) }
    var essayText by remember { mutableStateOf("") }
    var interactionAnswer by remember { mutableStateOf<Pair<String?, String>>(null to "") }
    var verdict by remember { mutableStateOf<PracticeVerdict?>(null) }
    var submitting by remember { mutableStateOf(false) }
    var showDone by remember { mutableStateOf(false) }
    var answeredCount by remember { mutableIntStateOf(0) }
    var correctCount by remember { mutableIntStateOf(0) }
    var wrongCount by remember { mutableIntStateOf(0) }
    val answers = remember { mutableStateMapOf<String, String>() }

    fun loadState() {
        scope.launch {
            loading = true
            runCatching { repository.practiceState(recordId) }
                .onSuccess { state ->
                    record = state
                    answeredCount = state.answeredCount ?: state.answers.size
                    correctCount = state.correctCount
                    wrongCount = state.wrongCount
                    state.answers.forEach { a -> a.answerJson?.let { answers[a.paperQuestionId] = it } }
                    val questions = state.questions.ifEmpty { listOfNotNull(state.question) }
                    index = questions.indexOfFirst { answers[it.questionId].isNullOrBlank() }.coerceAtLeast(0)
                    loading = false
                    error = null
                }
                .onFailure { error = it.userMessage(); loading = false }
        }
    }

    LaunchedEffect(recordId) { loadState() }

    PageScaffold(
        title = record?.title ?: "在线练习",
        onBack = { showDone = true }
    ) { padding ->
        when {
            loading -> LoadingState(Modifier.padding(padding))
            error != null -> Column(Modifier.padding(padding).padding(16.dp)) {
                ErrorBanner(error!!)
                Spacer(Modifier.height(12.dp))
                SecondaryButton("重试", onClick = { loadState() })
            }
            record != null -> {
                val rec = record!!
                val questions = if (rec.questions.isNotEmpty()) rec.questions else listOfNotNull(rec.question)
                val current = questions.getOrNull(index)
                val type = current?.let { it.type.ifBlank { it.typeCode.orEmpty() } }.orEmpty()
                val blanks = current?.blanks?.coerceAtLeast(1) ?: 1

                fun restore() {
                    val question = current ?: return
                    val saved = answers[question.questionId]
                    selected = emptyList()
                    fillInputs = emptyList()
                    essayText = ""
                    interactionAnswer = null to ""
                    if (isChoice(type)) {
                        selected = parseStringList(saved)
                    } else if (isEssay(type)) {
                        essayText = saved.orEmpty()
                    } else if (isAdvanced(type)) {
                        interactionAnswer = saved to ""
                    } else if (type == "FILL") {
                        fillInputs = parseStringList(saved)
                    }
                }

                fun goTo(target: Int) {
                    if (target < 0 || target >= questions.size) return
                    verdict = null
                    index = target
                    restore()
                }

                LaunchedEffect(index, questions.size) { restore() }

                fun payload(): String? {
                    val question = current ?: return null
                    return when {
                        isChoice(type) -> {
                            if (selected.isEmpty()) null
                            else if (type == "MULTIPLE") buildJsonArray { selected.forEach { add(JsonPrimitive(it)) } }.toString()
                            else selected.first()
                        }
                        isAdvanced(type) -> interactionAnswer.first ?: interactionAnswer.second.ifBlank { null }
                        isEssay(type) -> essayText.trim().ifBlank { null }
                        type == "FILL" -> {
                            val filled = List(blanks) { fillInputs.getOrElse(it) { "" } }
                            if (filled.none { it.isNotBlank() }) null
                            else buildJsonArray { filled.forEach { add(JsonPrimitive(it)) } }.toString()
                        }
                        else -> null
                    }
                }

                fun submitCurrent() {
                    val question = current ?: return
                    if (submitting || verdict != null) return
                    val answer = payload()
                    if (answer.isNullOrBlank()) {
                        context.toast("请先作答本题")
                        return
                    }
                    scope.launch {
                        submitting = true
                        val startedAt = System.currentTimeMillis()
                        runCatching {
                            repository.practiceAnswer(
                                rec.recordId,
                                PracticeAnswerRequest(
                                    questionId = question.questionId.ifBlank { question.paperQuestionId },
                                    answerJson = answer,
                                    elapsedMs = (System.currentTimeMillis() - startedAt).coerceAtLeast(0)
                                )
                            )
                        }.onSuccess { outcome ->
                            answers[question.questionId] = answer
                            val expected = outcome.expected.map { it }
                            verdict = PracticeVerdict(
                                correct = outcome.correct,
                                expectedText = if (outcome.correct == false && expected.isNotEmpty()) expected.joinToString(" | ") else null,
                                expected = expected,
                                expectedKeys = if (outcome.correct == false && isChoice(type)) expected.map { it.uppercase() } else emptyList(),
                                analysis = outcome.analysis,
                                answeredCount = outcome.answeredCount,
                                correctCount = outcome.correctCount,
                                wrongCount = outcome.wrongCount
                            )
                            answeredCount = outcome.answeredCount ?: (answeredCount + 1)
                            correctCount = outcome.correctCount ?: (correctCount + if (outcome.correct == true) 1 else 0)
                            wrongCount = outcome.wrongCount ?: (wrongCount + if (outcome.correct == false) 1 else 0)
                            if (index >= questions.size - 1 && answeredCount >= questions.size) showDone = true
                        }.onFailure { context.toast(it.userMessage()) }
                        submitting = false
                    }
                }

                fun next() {
                    verdict = null
                    if (index >= questions.size - 1) {
                        showDone = true
                    } else {
                        index += 1
                        restore()
                    }
                }

                fun finishAndExit() {
                    scope.launch {
                        runCatching { repository.practiceFinish(rec.recordId) }
                            .onSuccess { result ->
                                val awarded = ((result as? JsonObject)?.get("awardedPoints") as? JsonPrimitive)?.intOrNull ?: 0
                                context.toast(if (awarded > 0) "练习完成，获得 $awarded 积分" else "练习已完成，错题已收录")
                                nav.back()
                            }
                            .onFailure { context.toast(it.userMessage()) }
                    }
                }

                val progress = if (questions.isEmpty()) 0 else (answeredCount * 100 / questions.size).coerceIn(0, 100)

                Column(Modifier.padding(padding).fillMaxSize()) {
                    Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(horizontal = 14.dp, vertical = 10.dp)) {
                        SectionCard {
                            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                                Text(
                                    "${rec.title ?: "练习"} · 第 ${rec.attemptNo ?: 1} 次",
                                    fontSize = 14.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    modifier = Modifier.weight(1f),
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                                Text("已答 $answeredCount/${rec.questionCount ?: questions.size}", fontSize = 12.sp, color = Tokens.TextSecondary)
                            }
                            Spacer(Modifier.height(8.dp))
                            LinearProgressIndicator(
                                progress = { progress / 100f },
                                modifier = Modifier.fillMaxWidth().height(6.dp).clip(RoundedCornerShape(3.dp)),
                                color = Tokens.Primary,
                                trackColor = Tokens.PrimarySoft
                            )
                            Spacer(Modifier.height(8.dp))
                            Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                                Text("对 $correctCount", fontSize = 12.sp, color = Tokens.TextSecondary)
                                Text("错 $wrongCount", fontSize = 12.sp, color = Tokens.TextSecondary)
                                Text("共 ${questions.size} 题", fontSize = 12.sp, color = Tokens.TextSecondary)
                            }
                        }

                        if (questions.isNotEmpty()) {
                            Spacer(Modifier.height(12.dp))
                            SectionCard(padding = 10.dp) {
                                Row(
                                    Modifier.horizontalScroll(rememberScrollState()),
                                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                                ) {
                                    questions.forEachIndexed { i, q ->
                                        val answered = !answers[q.questionId].isNullOrBlank()
                                        Box(
                                            Modifier
                                                .size(32.dp)
                                                .clip(RoundedCornerShape(8.dp))
                                                .background(
                                                    when {
                                                        i == index -> Color(0xFFF0F7FF)
                                                        answered -> Color(0xFFF0FFF4)
                                                        else -> Tokens.Surface
                                                    }
                                                )
                                                .border(
                                                    1.dp,
                                                    when {
                                                        i == index -> Tokens.Primary
                                                        answered -> Color(0xFF9FD8B5)
                                                        else -> Tokens.Border
                                                    },
                                                    RoundedCornerShape(8.dp)
                                                )
                                                .clickable { goTo(i) },
                                            contentAlignment = Alignment.Center
                                        ) {
                                            Text(
                                                "${i + 1}",
                                                fontSize = 13.sp,
                                                fontWeight = if (i == index) FontWeight.Bold else FontWeight.Normal,
                                                color = when {
                                                    i == index -> Tokens.Primary
                                                    answered -> Color(0xFF129146)
                                                    else -> Tokens.TextSecondary
                                                }
                                            )
                                        }
                                    }
                                }
                            }
                        }

                        if (current == null) {
                            Spacer(Modifier.height(12.dp))
                            EmptyState("本题暂无内容")
                        } else {
                            Spacer(Modifier.height(12.dp))
                            SectionCard {
                                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                                    TagPill(typeText(type), Tokens.Primary, Tokens.PrimarySoft)
                                    Spacer(Modifier.width(8.dp))
                                    Text("第 ${index + 1} 题 / 共 ${questions.size} 题", fontSize = 12.sp, color = Tokens.TextSecondary)
                                    Spacer(Modifier.weight(1f))
                                    Text("${Formatters.scoreText(current.score)} 分", fontSize = 12.sp, color = Tokens.TextSecondary)
                                }
                                Spacer(Modifier.height(12.dp))
                                RichContentView(current.stem, fontSizeSp = 15)
                                Spacer(Modifier.height(12.dp))

                                when {
                                    isChoice(type) -> {
                                        val expectedKeys = verdict?.expectedKeys.orEmpty().map { it.uppercase() }
                                        current.options.forEach { option ->
                                            val isSel = selected.contains(option.key)
                                            val showCorrect = verdict != null && expectedKeys.contains(option.key.uppercase())
                                            Row(
                                                Modifier.fillMaxWidth().padding(bottom = 10.dp)
                                                    .clip(RoundedCornerShape(10.dp))
                                                    .background(
                                                        when {
                                                            showCorrect -> Tokens.SuccessSoft
                                                            isSel -> Color(0xFFF0F7FF)
                                                            else -> Tokens.Surface
                                                        }
                                                    )
                                                    .border(
                                                        1.dp,
                                                        when {
                                                            showCorrect -> Tokens.Success
                                                            isSel -> Tokens.Primary
                                                            else -> Tokens.Border
                                                        },
                                                        RoundedCornerShape(10.dp)
                                                    )
                                                    .clickable(enabled = verdict == null) {
                                                        selected = if (type == "MULTIPLE") {
                                                            if (selected.contains(option.key)) selected - option.key else selected + option.key
                                                        } else listOf(option.key)
                                                    }
                                                    .padding(12.dp),
                                                verticalAlignment = Alignment.Top
                                            ) {
                                                Box(
                                                    Modifier.size(26.dp).clip(RoundedCornerShape(13.dp))
                                                        .background(
                                                            when {
                                                                showCorrect -> Tokens.Success
                                                                isSel -> Tokens.Primary
                                                                else -> Tokens.SurfaceAlt
                                                            }
                                                        ),
                                                    contentAlignment = Alignment.Center
                                                ) {
                                                    Text(
                                                        option.key,
                                                        fontSize = 12.sp,
                                                        fontWeight = FontWeight.SemiBold,
                                                        color = if (showCorrect || isSel) Color.White else Tokens.TextSecondary
                                                    )
                                                }
                                                Spacer(Modifier.width(10.dp))
                                                HtmlText(option.text.ifBlank { option.content.orEmpty() }, fontSizeSp = 14)
                                            }
                                        }
                                    }
                                    isAdvanced(type) -> QuestionInteraction(
                                        question = current,
                                        answerJson = interactionAnswer.first,
                                        answerText = interactionAnswer.second,
                                        onChange = { json, text -> interactionAnswer = json to text }
                                    )
                                    isEssay(type) -> OutlinedTextField(
                                        value = essayText,
                                        onValueChange = { essayText = it },
                                        placeholder = { Text("请输入作答内容", fontSize = 13.sp) },
                                        minLines = 5,
                                        enabled = verdict == null,
                                        modifier = Modifier.fillMaxWidth(),
                                        colors = OutlinedTextFieldDefaults.colors(
                                            focusedBorderColor = Tokens.Primary,
                                            unfocusedBorderColor = Tokens.Border
                                        )
                                    )
                                    else -> List(blanks) { i ->
                                        OutlinedTextField(
                                            value = fillInputs.getOrElse(i) { "" },
                                            onValueChange = { value ->
                                                val next = fillInputs.toMutableList()
                                                while (next.size <= i) next.add("")
                                                next[i] = value
                                                fillInputs = next
                                            },
                                            label = { Text("第 ${i + 1} 空", fontSize = 12.sp) },
                                            singleLine = true,
                                            enabled = verdict == null,
                                            modifier = Modifier.fillMaxWidth().padding(bottom = 10.dp),
                                            shape = RoundedCornerShape(10.dp),
                                            colors = OutlinedTextFieldDefaults.colors(
                                                focusedBorderColor = Tokens.Primary,
                                                unfocusedBorderColor = Tokens.Border
                                            )
                                        )
                                    }
                                }

                                verdict?.let { v ->
                                    Spacer(Modifier.height(10.dp))
                                    Box(
                                        Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                                            .background(
                                                when (v.correct) {
                                                    true -> Tokens.SuccessSoft
                                                    false -> Tokens.DangerSoft
                                                    null -> Color(0xFFF0F7FF)
                                                }
                                            )
                                            .padding(12.dp)
                                    ) {
                                        Column {
                                            Text(
                                                when (v.correct) {
                                                    true -> "回答正确"
                                                    false -> "回答错误"
                                                    null -> "已提交，主观题不自动判分"
                                                },
                                                fontSize = 15.sp,
                                                fontWeight = FontWeight.SemiBold,
                                                color = when (v.correct) {
                                                    true -> Tokens.Success
                                                    false -> Tokens.Danger
                                                    null -> Tokens.Primary
                                                }
                                            )
                                            val expectedText = v.expectedText ?: v.expected.joinToString(" / ")
                                            if (v.correct == false && expectedText.isNotBlank()) {
                                                Spacer(Modifier.height(6.dp))
                                                Text("正确答案：$expectedText", fontSize = 13.sp, color = Tokens.Success)
                                            }
                                            if (!v.analysis.isNullOrBlank()) {
                                                Spacer(Modifier.height(8.dp))
                                                RichContentView(v.analysis, fontSizeSp = 13)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Column(
                        Modifier.fillMaxWidth().background(Tokens.Surface).padding(12.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        PrimaryButton(
                            if (submitting) "提交中…" else "提交本题",
                            onClick = { submitCurrent() },
                            enabled = !submitting && verdict == null && current != null
                        )
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                            SecondaryButton("上一题", onClick = { goTo(index - 1) }, enabled = index > 0, modifier = Modifier.weight(1f))
                            SecondaryButton("下一题", onClick = { goTo(index + 1) }, enabled = index < questions.size - 1, modifier = Modifier.weight(1f))
                            SecondaryButton("进入下一题", onClick = { next() }, modifier = Modifier.weight(1f))
                        }
                        SecondaryButton("结束练习", onClick = { showDone = true }, modifier = Modifier.fillMaxWidth())
                    }
                }

                if (showDone) {
                    AlertDialog(
                        onDismissRequest = { showDone = false },
                        title = { Text("练习进度") },
                        text = {
                            Column {
                                Text("已作答 $answeredCount/${rec.questionCount ?: questions.size} 题")
                                Spacer(Modifier.height(4.dp))
                                Text("正确 $correctCount 题 · 错误 $wrongCount 题", fontSize = 13.sp, color = Tokens.TextSecondary)
                                Spacer(Modifier.height(4.dp))
                                Text("结束后错题会自动收录到错题集", fontSize = 13.sp, color = Tokens.TextSecondary)
                            }
                        },
                        confirmButton = { TextButton(onClick = { showDone = false; finishAndExit() }) { Text("结束并退出") } },
                        dismissButton = { TextButton(onClick = { showDone = false }) { Text("继续练习") } }
                    )
                }
            }
        }
    }
}

private fun isChoice(type: String): Boolean = type in listOf("SINGLE", "MULTIPLE", "JUDGE")

private fun isEssay(type: String): Boolean = type in listOf("ESSAY", "TRANSLATION", "COMPOSITE")

private fun isAdvanced(type: String): Boolean =
    type.isNotBlank() && type !in listOf("SINGLE", "MULTIPLE", "JUDGE", "FILL", "ESSAY", "TRANSLATION", "COMPOSITE")

private fun parseStringList(raw: String?): List<String> {
    if (raw.isNullOrBlank()) return emptyList()
    return runCatching {
        val element = AppJson.parseToJsonElement(raw)
        when (element) {
            is JsonArray -> element.mapNotNull { (it as? JsonPrimitive)?.content }
            is JsonPrimitive -> listOf(element.content)
            else -> emptyList()
        }
    }.getOrDefault(emptyList())
}

@Composable
fun WrongScreen(repository: CandidateRepository, nav: AppNav) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var source by remember { mutableStateOf("") }
    var reviewOnly by remember { mutableStateOf(false) }
    val expanded = remember { mutableStateMapOf<String, Boolean>() }
    val controller = rememberRemote("wrong-$source-$reviewOnly") {
        repository.wrongQuestions(
            sourceType = source.takeIf { it.isNotBlank() },
            includeMastered = if (reviewOnly) false else null
        )
    }

    PageScaffold(title = "我的错题集", onBack = { nav.back() }) { padding ->
        Column(Modifier.padding(padding).fillMaxSize()) {
            Row(
                Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 8.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                listOf("" to "全部", "EXAM" to "考试", "PRACTICE" to "练习").forEach { (value, label) ->
                    FilterChip(
                        selected = source == value,
                        onClick = { source = value },
                        label = { Text(label, fontSize = 12.sp) }
                    )
                }
                Spacer(Modifier.weight(1f))
                SmallAction(if (reviewOnly) "看全部" else "只看待复习", onClick = { reviewOnly = !reviewOnly })
            }
            AsyncContent(
                controller.state,
                onRetry = { controller.reload() },
                emptyCheck = { it.isEmpty() },
                emptyText = "太棒了，暂无错题"
            ) { list ->
                Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 16.dp, vertical = 4.dp)) {
                    list.forEach { wrong ->
                        WrongCard(
                            wrong = wrong,
                            expanded = expanded[wrong.id] == true,
                            onToggle = { expanded[wrong.id] = !(expanded[wrong.id] ?: false) },
                            onToggleMaster = {
                                scope.launch {
                                    runCatching {
                                        if (wrong.mastered) repository.unmasterWrong(wrong.id) else repository.masterWrong(wrong.id)
                                    }.onSuccess {
                                        context.toast(if (wrong.mastered) "已标记为待复习" else "已标记掌握")
                                        controller.reload()
                                    }.onFailure { context.toast(it.userMessage()) }
                                }
                            }
                        )
                    }
                    Spacer(Modifier.height(20.dp))
                }
            }
        }
    }
}

@Composable
private fun WrongCard(wrong: WrongQuestion, expanded: Boolean, onToggle: () -> Unit, onToggleMaster: () -> Unit) {
    val type = wrongTypeCode(wrong)
    val question = Question(
        paperQuestionId = wrong.questionId,
        questionId = wrong.questionId,
        type = type,
        typeCode = wrong.typeCode,
        interactionType = wrong.interactionType,
        interaction = wrong.interaction,
        group = wrong.group
    )
    val items = interactionItems(question)
    val imageUrl = interactionOf(question)?.str("imageUrl")
    SectionCard(Modifier.padding(vertical = 6.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            TagPill("${wrong.wrongCount} 次错误", Tokens.Danger, Tokens.DangerSoft)
            Spacer(Modifier.width(6.dp))
            TagPill(typeText(type), Tokens.Primary, Tokens.PrimarySoft)
            Spacer(Modifier.width(6.dp))
            TagPill(
                if (wrong.mastered) "已掌握" else "待复习",
                if (wrong.mastered) Tokens.Success else Tokens.Warning,
                if (wrong.mastered) Tokens.SuccessSoft else Tokens.WarningSoft
            )
            Spacer(Modifier.weight(1f))
            Text((wrong.lastWrongAt ?: "-").replace("T", " ").take(16), fontSize = 11.sp, color = Tokens.TextTertiary)
        }
        if (!wrong.group?.material.isNullOrBlank()) {
            Spacer(Modifier.height(9.dp))
            Column(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                    .background(Color(0xFFF8FAFC)).border(1.dp, Tokens.Border, RoundedCornerShape(10.dp)).padding(12.dp)
            ) {
                Text(wrong.group?.title.orEmpty(), fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                Spacer(Modifier.height(6.dp))
                RichContentView(wrong.group?.material, fontSizeSp = 15)
            }
        }
        Spacer(Modifier.height(8.dp))
        Row(
            Modifier.fillMaxWidth().clickable(onClick = onToggle),
            verticalAlignment = Alignment.Top
        ) {
            Column(Modifier.weight(1f)) {
                if (wrong.stem.isNullOrBlank()) Text("题目内容", fontSize = 15.sp)
                else RichContentView(wrong.stem, fontSizeSp = 15)
            }
            Icon(
                if (expanded) Icons.Filled.KeyboardArrowDown else Icons.Filled.KeyboardArrowRight,
                contentDescription = null,
                tint = Tokens.TextTertiary
            )
        }
        if (!wrong.lastWrongAt.isNullOrBlank()) {
            Spacer(Modifier.height(5.dp))
            Text(wrong.lastWrongAt!!.replace("T", " ").take(16), fontSize = 11.sp, color = Tokens.TextTertiary)
        }
        if (wrong.options.isNotEmpty()) {
            Spacer(Modifier.height(10.dp))
            wrong.options.forEach { option ->
                Row(
                    Modifier.fillMaxWidth().padding(vertical = 3.dp)
                        .clip(RoundedCornerShape(8.dp))
                        .background(if (option.correct) Tokens.SuccessSoft else Tokens.Surface)
                        .border(1.dp, if (option.correct) Tokens.Success else Tokens.Border, RoundedCornerShape(8.dp))
                        .padding(10.dp),
                    verticalAlignment = Alignment.Top
                ) {
                    Box(
                        Modifier.size(24.dp).clip(RoundedCornerShape(12.dp))
                            .background(if (option.correct) Tokens.Success else Tokens.SurfaceAlt),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(option.key, fontSize = 11.sp, color = if (option.correct) Color.White else Tokens.TextSecondary)
                    }
                    Spacer(Modifier.width(9.dp))
                    Box(Modifier.weight(1f)) {
                        HtmlText(option.text.ifBlank { option.content.orEmpty() }, fontSizeSp = 14)
                    }
                    if (option.correct) Text("正确答案", fontSize = 11.sp, color = Tokens.Success)
                }
            }
        }
        if (!imageUrl.isNullOrBlank()) {
            Spacer(Modifier.height(10.dp))
            coil.compose.AsyncImage(
                model = imageUrl,
                contentDescription = "题目图片",
                modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp)),
                contentScale = ContentScale.FillWidth
            )
        } else if (items.isNotEmpty()) {
            Spacer(Modifier.height(10.dp))
            items.forEach { item ->
                Row(
                    Modifier.fillMaxWidth().padding(vertical = 3.dp)
                        .clip(RoundedCornerShape(8.dp))
                        .background(Tokens.Surface)
                        .border(1.dp, Tokens.Border, RoundedCornerShape(8.dp))
                        .padding(10.dp),
                    verticalAlignment = Alignment.Top
                ) {
                    Box(
                        Modifier.size(24.dp).clip(RoundedCornerShape(12.dp)).background(Tokens.SurfaceAlt),
                        contentAlignment = Alignment.Center
                    ) { Text(item.key, fontSize = 11.sp, color = Tokens.TextSecondary) }
                    Spacer(Modifier.width(9.dp))
                    Box(Modifier.weight(1f)) { HtmlText(item.content, fontSizeSp = 14) }
                }
            }
        }
        if (expanded) {
            Spacer(Modifier.height(10.dp))
            Text("答案：${wrongDisplayAnswer(wrong)}", fontSize = 13.sp, color = Tokens.TextPrimary)
            if (!wrong.analysis.isNullOrBlank()) {
                Spacer(Modifier.height(8.dp))
                Box(
                    Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))
                        .background(Tokens.SurfaceAlt.copy(alpha = 0.6f)).padding(12.dp)
                ) {
                    Column {
                        Text("解析", fontSize = 11.sp, color = Tokens.TextSecondary)
                        Spacer(Modifier.height(4.dp))
                        RichContentView(wrong.analysis ?: "", fontSizeSp = 13)
                    }
                }
            }
        }
        Spacer(Modifier.height(10.dp))
        SmallAction(
            if (wrong.mastered) "标记待复习" else "我已掌握",
            onClick = onToggleMaster,
            color = if (wrong.mastered) Tokens.TextSecondary else Tokens.Success
        )
    }
}
