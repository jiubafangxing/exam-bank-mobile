package com.example.exammobile.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.exammobile.core.model.*
import com.example.exammobile.core.util.Formatters
import com.example.exammobile.core.util.UiState
import com.example.exammobile.data.CandidateRepository
import com.example.exammobile.ui.components.*
import com.example.exammobile.ui.navigation.AppNav
import com.example.exammobile.ui.theme.Tokens
import com.example.exammobile.ui.util.flattenJsonView
import com.example.exammobile.ui.util.rememberRemote
import com.example.exammobile.ui.util.toast
import com.example.exammobile.ui.util.userMessage
import com.example.exammobile.ui.viewmodel.AuthViewModel
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import java.util.UUID

@Composable
fun ScoreScreen(repository: CandidateRepository, nav: AppNav) {
    val context = LocalContext.current
    var records by remember { mutableStateOf<List<ScoreRecord>>(emptyList()) }
    var page by remember { mutableIntStateOf(1) }
    var total by remember { mutableLongStateOf(0L) }
    var loading by remember { mutableStateOf(true) }
    var error by remember { mutableStateOf<String?>(null) }
    var showAppeal by remember { mutableStateOf(false) }
    var appealExamId by remember { mutableStateOf("") }

    LaunchedEffect(page) {
        loading = true
        try {
            val res = repository.scores(page, 20)
            records = if (page == 1) res.records else records + res.records
            total = res.total
            error = null
        } catch (e: Exception) {
            error = e.userMessage()
        } finally {
            loading = false
        }
    }

    PageScaffold(title = "我的成绩", onBack = { nav.back() }) { padding ->
        Column(
            Modifier.padding(padding).fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp)
        ) {
            if (loading && records.isEmpty()) {
                LoadingState()
            } else if (error != null && records.isEmpty()) {
                ErrorBanner(error!!)
            } else if (records.isEmpty()) {
                EmptyState("暂无成绩记录")
            } else {
                records.forEach { score ->
                    SectionCard(Modifier.padding(bottom = 10.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(score.examName ?: "考试", fontSize = 15.sp, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f))
                            Text(Formatters.scoreText(score.totalScore), fontSize = 24.sp, fontWeight = FontWeight.Bold, color = Tokens.Primary)
                        }
                        Spacer(Modifier.height(6.dp))
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text("客观题 ${Formatters.scoreText(score.objectiveScore)}", fontSize = 12.sp, color = Tokens.TextSecondary)
                            Spacer(Modifier.width(16.dp))
                            Text("主观题 ${Formatters.scoreText(score.subjectiveScore)}", fontSize = 12.sp, color = Tokens.TextSecondary)
                            Spacer(Modifier.weight(1f))
                            if (score.status == "PUBLISHED") {
                                TagPill("已发布", Tokens.Success, Tokens.SuccessSoft)
                            } else {
                                TagPill("待发布", Tokens.Warning, Tokens.WarningSoft)
                            }
                        }
                        if (!score.publishedAt.isNullOrBlank()) {
                            Spacer(Modifier.height(6.dp))
                            Text("发布时间：${score.publishedAt}", fontSize = 11.sp, color = Tokens.TextTertiary)
                        }
                        Spacer(Modifier.height(8.dp))
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                            SmallAction("成绩申诉") {
                                appealExamId = score.examId
                                showAppeal = true
                            }
                        }
                    }
                }
                if (records.size < total) {
                    SecondaryButton(
                        "加载更多",
                        onClick = { page += 1 },
                        modifier = Modifier.fillMaxWidth()
                    )
                }
            }
        }
    }

    AppealDialog(
        visible = showAppeal,
        repository = repository,
        onDismiss = { showAppeal = false },
        onSubmitted = { context.toast("申诉已提交") },
        examId = appealExamId,
        titleText = "成绩申诉（整场考试）"
    )
}

@Composable
fun AnalysisScreen(repository: CandidateRepository, nav: AppNav) {
    val controller = rememberRemote("analysis") { repository.analysis() }
    PageScaffold(title = "个人分析", onBack = { nav.back() }) { padding ->
        AsyncContent(controller.state, onRetry = { controller.reload() }) { a: AnalysisView ->
            val weak = (a.weakPoints.ifEmpty { a.weakestTypes })
            Column(Modifier.padding(padding).fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp)) {
                SectionCard {
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceAround) {
                        AnalysisCell("总考试", "${a.totalExams}")
                        AnalysisCell("已参加", "${a.attendedExams ?: a.totalExams}")
                        AnalysisCell("平均分", Formatters.scoreText(a.avgScore ?: a.averageScore))
                        AnalysisCell("及格率", "${a.passRate.toInt()}%")
                    }
                }
                Spacer(Modifier.height(12.dp))
                SectionCard {
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceAround) {
                        AnalysisCell("最低分", Formatters.scoreText(a.lowestScore))
                        AnalysisCell("最高分", Formatters.scoreText(a.highestScore))
                    }
                    if (a.studyMinutes > 0) {
                        Spacer(Modifier.height(8.dp))
                        KeyValueRow("学习时长", "${a.studyMinutes} 分钟")
                    }
                }
                if (weak.isNotEmpty()) {
                    SectionTitle("薄弱知识点")
                    SectionCard {
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            weak.forEach { point ->
                                TagPill(Formatters.questionTypeLabel(point), Tokens.Warning, Tokens.WarningSoft)
                            }
                        }
                    }
                }
                if (a.trend.isNotEmpty()) {
                    SectionTitle("成绩趋势")
                    SectionCard {
                        a.trend.forEach { point ->
                            Row(Modifier.fillMaxWidth().padding(vertical = 6.dp), horizontalArrangement = Arrangement.SpaceBetween) {
                                Text(point.label, fontSize = 13.sp, color = Tokens.TextSecondary)
                                Text(Formatters.scoreText(point.value), fontSize = 14.sp, color = Tokens.Primary, fontWeight = FontWeight.SemiBold)
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun AnalysisCell(label: String, value: String) {
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Text(value, fontSize = 19.sp, fontWeight = FontWeight.Bold, color = Tokens.Primary)
        Text(label, fontSize = 12.sp, color = Tokens.TextSecondary)
    }
}

@Composable
fun RankingScreen(repository: CandidateRepository, nav: AppNav) {
    var tab by remember { mutableIntStateOf(0) }
    val pointsController = rememberRemote("points") { repository.pointsRanking() }
    val classController = rememberRemote("classRank") { repository.classRanking() }
    PageScaffold(title = "排行榜", onBack = { nav.back() }) { padding ->
        Column(Modifier.padding(padding).fillMaxSize()) {
            TabRow(selectedTabIndex = tab, containerColor = Tokens.Surface) {
                Tab(selected = tab == 0, onClick = { tab = 0 }) { Text("积分排行", modifier = Modifier.padding(12.dp)) }
                Tab(selected = tab == 1, onClick = { tab = 1 }) { Text("班级排行", modifier = Modifier.padding(12.dp)) }
            }
            val isClass = tab == 1
            val controller = if (isClass) classController else pointsController
            AsyncContent(controller.state, onRetry = { controller.reload() }, emptyCheck = { it.isEmpty() }, emptyText = "暂无排行") { rows: List<RankingRow> ->
                Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp)) {
                    rows.forEach { row ->
                        val title = if (isClass) (row.className ?: row.classId ?: "") else row.name.ifBlank { row.memberNo ?: row.userId ?: "" }
                        val subtitle = if (isClass) "${row.participants ?: 0} 人参考" else (row.levelCode ?: "")
                        val value = if (isClass) Formatters.scoreText(row.averageScore ?: row.score) else "${row.points ?: 0} 分"
                        SectionCard(Modifier.padding(vertical = 4.dp)) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text(
                                    "${row.rank ?: 0}",
                                    fontSize = 16.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = if ((row.rank ?: 0) <= 3) Tokens.Warning else Tokens.TextSecondary,
                                    modifier = Modifier.width(36.dp)
                                )
                                Column(Modifier.weight(1f)) {
                                    Text(title, fontSize = 15.sp, fontWeight = if (row.isMe == true) FontWeight.Bold else FontWeight.Medium)
                                    if (subtitle.isNotBlank()) {
                                        Text(subtitle, fontSize = 12.sp, color = Tokens.TextSecondary)
                                    }
                                }
                                Text(value, fontSize = 15.sp, color = Tokens.Primary, fontWeight = FontWeight.SemiBold)
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun ClassScreen(repository: CandidateRepository, nav: AppNav) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var tab by remember { mutableIntStateOf(0) }
    var keyword by remember { mutableStateOf("") }
    var paidFilter by remember { mutableStateOf("") }
    var sort by remember { mutableStateOf("") }
    var reload by remember { mutableIntStateOf(0) }
    var passwordDialog by remember { mutableStateOf(false) }
    var passwordValue by remember { mutableStateOf("") }
    var pendingClass by remember { mutableStateOf<ClassItem?>(null) }
    var paidTarget by remember { mutableStateOf<ClassItem?>(null) }

    val controller = rememberRemote("classes-$tab-$paidFilter-$sort-$reload") {
        if (tab == 1) repository.myClasses()
        else repository.classes(buildMap {
            if (keyword.isNotBlank()) put("keyword", keyword.trim())
            if (paidFilter.isNotEmpty()) put("paid", paidFilter)
            if (sort.isNotEmpty()) put("sort", sort)
        })
    }

    fun doJoin(item: ClassItem, password: String? = null) {
        scope.launch {
            runCatching { repository.joinClass(item.id, password = password) }
                .onSuccess { context.toast("已加入"); reload += 1 }
                .onFailure { context.toast(it.userMessage()) }
        }
    }

    fun join(item: ClassItem) {
        when (item.joinMode) {
            "PAID" -> paidTarget = item
            "PASSWORD" -> { pendingClass = item; passwordValue = ""; passwordDialog = true }
            else -> doJoin(item)
        }
    }

    PageScaffold(title = "班级", onBack = { nav.back() }) { padding ->
        Column(Modifier.padding(padding).fillMaxSize()) {
            Column(Modifier.padding(horizontal = 16.dp, vertical = 8.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    OutlinedTextField(
                        value = keyword,
                        onValueChange = { keyword = it },
                        placeholder = { Text("搜索班级") },
                        singleLine = true,
                        modifier = Modifier.weight(1f),
                        colors = OutlinedTextFieldDefaults.colors(focusedBorderColor = Tokens.Primary, unfocusedBorderColor = Tokens.Border)
                    )
                    Spacer(Modifier.width(8.dp))
                    SecondaryButton("搜索", onClick = { reload += 1 })
                }
                Row(
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    modifier = Modifier.padding(top = 8.dp).horizontalScroll(rememberScrollState())
                ) {
                    listOf("" to "全部", "false" to "免费", "true" to "付费").forEach { (value, label) ->
                        FilterChip(selected = paidFilter == value, onClick = { paidFilter = value }, label = { Text(label, fontSize = 12.sp) })
                    }
                    listOf("" to "默认", "priceAsc" to "价格↑", "priceDesc" to "价格↓", "students" to "人数", "newest" to "最新").forEach { (value, label) ->
                        FilterChip(selected = sort == value, onClick = { sort = value }, label = { Text(label, fontSize = 12.sp) })
                    }
                }
            }
            TabRow(selectedTabIndex = tab, containerColor = Tokens.Surface) {
                Tab(selected = tab == 0, onClick = { tab = 0 }) { Text("全部班级", modifier = Modifier.padding(12.dp)) }
                Tab(selected = tab == 1, onClick = { tab = 1 }) { Text("我的班级", modifier = Modifier.padding(12.dp)) }
            }
            AsyncContent(controller.state, onRetry = { controller.reload() }, emptyCheck = { it.isEmpty() }, emptyText = "暂无班级") { list ->
                Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp)) {
                    list.forEach { cls ->
                        SectionCard(Modifier.padding(bottom = 10.dp)) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                if (!cls.coverUrl.isNullOrBlank()) {
                                    coil.compose.AsyncImage(
                                        model = cls.coverUrl,
                                        contentDescription = null,
                                        modifier = Modifier.size(72.dp).clip(RoundedCornerShape(10.dp)),
                                        contentScale = androidx.compose.ui.layout.ContentScale.Crop
                                    )
                                    Spacer(Modifier.width(12.dp))
                                }
                                Column(Modifier.weight(1f)) {
                                    Text(cls.name, fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
                                    Text(cls.description ?: "暂无简介", fontSize = 12.sp, color = Tokens.TextSecondary, maxLines = 2)
                                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.padding(top = 4.dp)) {
                                        TagPill(joinModeText(cls.joinMode))
                                        if ((cls.price ?: 0.0) > 0) {
                                            Text("¥${Formatters.scoreText(cls.price)}", fontSize = 12.sp, color = Tokens.Danger)
                                        }
                                        Text("${cls.studentCount ?: cls.memberCount} 人", fontSize = 12.sp, color = Tokens.TextSecondary)
                                    }
                                }
                                when {
                                    cls.joined -> TagPill("已加入", Tokens.Success, Tokens.SuccessSoft)
                                    cls.joinStatus == "PENDING" -> TagPill("审核中", Tokens.Warning, Tokens.WarningSoft)
                                    else -> SecondaryButton("加入", onClick = { join(cls) })
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    if (passwordDialog && pendingClass != null) {
        AlertDialog(
            onDismissRequest = { passwordDialog = false },
            title = { Text("班级密码") },
            text = {
                OutlinedTextField(
                    value = passwordValue,
                    onValueChange = { passwordValue = it },
                    placeholder = { Text("请输入班级加入密码") },
                    singleLine = true
                )
            },
            confirmButton = {
                TextButton(onClick = {
                    val target = pendingClass
                    passwordDialog = false
                    if (target != null) doJoin(target, passwordValue)
                }) { Text("加入") }
            },
            dismissButton = { TextButton(onClick = { passwordDialog = false }) { Text("取消") } }
        )
    }

    val target = paidTarget
    if (target != null) {
        AlertDialog(
            onDismissRequest = { paidTarget = null },
            title = { Text("付费加入") },
            text = { Text("需支付 ¥${Formatters.scoreText(target.price)}，确认支付？") },
            confirmButton = {
                TextButton(onClick = {
                    paidTarget = null
                    scope.launch {
                        runCatching {
                            val order = repository.createOrder("CLASS", target.id)
                            repository.payOrder(order.id)
                            repository.joinClass(target.id)
                        }.onSuccess { context.toast("已加入"); reload += 1 }
                            .onFailure { context.toast(it.userMessage()) }
                    }
                }) { Text("确认支付") }
            },
            dismissButton = { TextButton(onClick = { paidTarget = null }) { Text("取消") } }
        )
    }
}

private fun joinModeText(mode: String?): String = when (mode) {
    "FREE" -> "免费加入"
    "PASSWORD" -> "密码加入"
    "PAID" -> "付费加入"
    "APPROVAL" -> "审核加入"
    else -> "加入"
}

@Composable
fun ExamGroupScreen(repository: CandidateRepository, nav: AppNav) {
    val controller = rememberRemote("groups") { repository.examGroups() }
    val expanded = remember { mutableStateMapOf<String, Boolean>() }
    PageScaffold(title = "考试组进度", onBack = { nav.back() }) { padding ->
        AsyncContent(controller.state, onRetry = { controller.reload() }, emptyCheck = { it.isEmpty() }, emptyText = "暂无考试组") { list ->
            Column(Modifier.padding(padding).fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp)) {
                list.forEach { group ->
                    val isOpen = expanded[group.id] ?: true
                    SectionCard(Modifier.padding(bottom = 10.dp)) {
                        Row(
                            Modifier.fillMaxWidth().clickable { expanded[group.id] = !isOpen },
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Column(Modifier.weight(1f)) {
                                Text(group.name, fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
                                Text(
                                    (if (group.groupType == "ALL_PASS") "通关：全部通过" else "闯关：按顺序解锁") +
                                        " · 及格线 ${Formatters.scoreText(group.passScore)}",
                                    fontSize = 12.sp,
                                    color = Tokens.TextSecondary
                                )
                            }
                            when {
                                group.passed == true -> TagPill("已通关", Tokens.Success, Tokens.SuccessSoft)
                                (group.passedCount ?: 0) > 0 -> TagPill("${group.passedCount}/${group.requiredCount ?: group.examCount}", Tokens.Warning, Tokens.WarningSoft)
                                else -> TagPill("0/${group.requiredCount ?: group.examCount}", Tokens.Primary, Tokens.PrimarySoft)
                            }
                        }
                        if (isOpen) {
                            if (group.items.isNotEmpty()) {
                                Spacer(Modifier.height(8.dp))
                                group.items.forEach { item ->
                                    Row(Modifier.fillMaxWidth().padding(vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) {
                                        Box(
                                            Modifier.size(24.dp).clip(RoundedCornerShape(12.dp)).background(Tokens.SurfaceAlt),
                                            contentAlignment = Alignment.Center
                                        ) {
                                            Text("${item.sortNo}", fontSize = 12.sp, color = Tokens.TextSecondary)
                                        }
                                        Spacer(Modifier.width(10.dp))
                                        Column(Modifier.weight(1f)) {
                                            Text(item.examName ?: item.examId, fontSize = 14.sp, color = Tokens.TextPrimary)
                                            Text("及格 ${Formatters.scoreText(item.passScore)}", fontSize = 11.sp, color = Tokens.TextSecondary)
                                        }
                                        val (label, fg, bg) = groupItemTag(item.status)
                                        TagPill(label, fg, bg)
                                    }
                                }
                            } else {
                                Spacer(Modifier.height(8.dp))
                                LinearProgressIndicator(
                                    progress = { (group.completedCount.toFloat() / (group.examCount.coerceAtLeast(1))).coerceIn(0f, 1f) },
                                    modifier = Modifier.fillMaxWidth(),
                                    color = Tokens.Primary
                                )
                                Spacer(Modifier.height(6.dp))
                                Text("共 ${group.examCount} 场 · 已完成 ${group.completedCount} 场", fontSize = 12.sp, color = Tokens.TextSecondary)
                            }
                        }
                    }
                }
            }
        }
    }
}

private fun groupItemTag(status: String): Triple<String, androidx.compose.ui.graphics.Color, androidx.compose.ui.graphics.Color> =
    when (status.uppercase()) {
        "PASSED" -> Triple("已通过", Tokens.Success, Tokens.SuccessSoft)
        "FAILED" -> Triple("未通过", Tokens.Danger, Tokens.DangerSoft)
        "AVAILABLE" -> Triple("可参加", Tokens.Primary, Tokens.PrimarySoft)
        "LOCKED" -> Triple("未解锁", Tokens.Warning, Tokens.WarningSoft)
        "NOT_PUBLISHED" -> Triple("成绩未发布", Tokens.Warning, Tokens.WarningSoft)
        else -> Triple(status, Tokens.TextSecondary, Tokens.SurfaceAlt)
    }

@Composable
fun MemberScreen(
    repository: CandidateRepository,
    nav: AppNav,
    pendingBizType: String? = null,
    pendingBizId: String? = null
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var reload by remember { mutableIntStateOf(0) }
    val profileController = rememberRemote("member-$reload") { repository.memberProfile() }
    val levelsController = rememberRemote("levels-$reload") { repository.memberLevels() }
    val ordersController = rememberRemote("orders-$reload") { repository.orders() }

    LaunchedEffect(pendingBizType, pendingBizId) {
        if (pendingBizType.isNullOrBlank() || pendingBizId.isNullOrBlank()) return@LaunchedEffect
        runCatching {
            val existing = repository.orders().firstOrNull {
                it.bizType == pendingBizType && it.bizId == pendingBizId
            }
            if (existing == null) {
                val order = repository.createOrder(pendingBizType, pendingBizId)
                repository.payOrder(order.id)
            }
        }.onSuccess {
            context.toast("支付成功")
            reload += 1
        }.onFailure { context.toast(it.userMessage()) }
    }

    PageScaffold(title = "会员中心", onBack = { nav.back() }) { padding ->
        Column(Modifier.padding(padding).fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp)) {
            when (val s = profileController.state) {
                is UiState.Success -> {
                    val p = s.data
                    val levels = (levelsController.state as? UiState.Success)?.data.orEmpty()
                    val levelName = p.levelName.ifBlank {
                        if (p.levelCode.isNullOrBlank() || p.levelCode == "BASIC") "基础会员"
                        else levels.firstOrNull { it.code.equals(p.levelCode, true) }?.name ?: p.levelCode.orEmpty()
                    }
                    GradientHero(gradient = Tokens.GoldGradient) {
                        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                            Column(Modifier.weight(1f)) {
                                Text(
                                    "${p.realName ?: "我"} · $levelName",
                                    fontSize = 19.sp, fontWeight = FontWeight.Bold, color = Color.White
                                )
                                Spacer(Modifier.height(4.dp))
                                Text(
                                    when {
                                        !p.vipExpireAt.isNullOrBlank() -> "VIP 有效期至 ${p.vipExpireAt.replace("T", " ").take(16)}"
                                        p.levelCode != null && p.levelCode != "BASIC" -> "长期有效"
                                        else -> "基础会员，购买等级享专属考试与练习"
                                    },
                                    fontSize = 12.sp, color = Color.White.copy(alpha = 0.9f)
                                )
                            }
                            Column(
                                horizontalAlignment = Alignment.End,
                                modifier = Modifier.clickable { nav.points() }
                            ) {
                                Text("${p.pointsBalance ?: p.points}", fontSize = 26.sp, fontWeight = FontWeight.Bold, color = Color.White)
                                Text("积分 ›", fontSize = 11.sp, color = Color.White.copy(alpha = 0.85f))
                            }
                        }
                    }
                    Spacer(Modifier.height(12.dp))
                    SectionCard {
                        Row(
                            Modifier.fillMaxWidth().clickable { nav.points() },
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Column(Modifier.weight(1f)) {
                                Text("积分中心", fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
                                Text("查看积分明细，使用积分参加练习或兑换会员", fontSize = 12.sp, color = Tokens.TextSecondary)
                            }
                            Text("›", fontSize = 18.sp, color = Tokens.TextTertiary)
                        }
                    }
                }
                is UiState.Loading -> LoadingState()
                is UiState.Error -> ErrorBanner(s.message)
                else -> Unit
            }

            SectionHeader(title = "会员等级")
            val levels = (levelsController.state as? UiState.Success)?.data
            if (levels.isNullOrEmpty()) {
                EmptyState("暂无在售等级")
            } else {
                levels.forEach { level ->
                    SectionCard(Modifier.padding(bottom = 8.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(Modifier.weight(1f)) {
                                Text(level.name, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
                                Text(
                                    "${level.durationDays ?: 0} 天 · ${level.description ?: ""}",
                                    fontSize = 12.sp, color = Tokens.TextSecondary
                                )
                                val benefits = level.benefitsJson?.let { raw ->
                                    runCatching {
                                        val arr = AppJson.parseToJsonElement(raw) as? kotlinx.serialization.json.JsonArray
                                        arr?.mapNotNull { (it as? kotlinx.serialization.json.JsonPrimitive)?.content }?.joinToString(" / ")
                                    }.getOrNull()
                                } ?: level.benefits.joinToString(" / ")
                                if (benefits.isNotBlank()) {
                                    Text(benefits, fontSize = 12.sp, color = Tokens.Primary)
                                }
                            }
                            Text("¥${Formatters.scoreText(level.price)}", fontSize = 16.sp, fontWeight = FontWeight.Bold, color = Tokens.Danger)
                        }
                        Spacer(Modifier.height(8.dp))
                        SecondaryButton(
                            if (((profileController.state as? UiState.Success)?.data?.levelCode
                                    ?: "").equals(level.code, true)) "续费" else "立即开通",
                            onClick = {
                            scope.launch {
                                runCatching {
                                    val order = repository.createOrder("VIP", level.code)
                                    repository.payOrder(order.id)
                                }.onSuccess { context.toast("开通成功"); reload += 1 }
                                    .onFailure { context.toast(it.userMessage()) }
                            }
                        })
                    }
                }
            }

            SectionHeader(title = "我的订单")
            val orders = (ordersController.state as? UiState.Success)?.data
            if (orders.isNullOrEmpty()) {
                EmptyState("暂无订单")
            } else {
                orders.forEach { order ->
                    SectionCard(Modifier.padding(bottom = 8.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(Modifier.weight(1f)) {
                                Text(bizText(order.bizType) + if (order.bizType == "VIP" && !order.bizId.isNullOrBlank()) " / ${order.bizId}" else "", fontSize = 14.sp, fontWeight = FontWeight.Medium)
                                Text("${order.orderNo ?: ""} · ${order.createdAt ?: ""}", fontSize = 11.sp, color = Tokens.TextSecondary)
                            }
                            Column(horizontalAlignment = Alignment.End) {
                                Text("¥${Formatters.scoreText(order.amount)}", fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = Tokens.Danger)
                                TagPill(Formatters.orderStatusLabel(order.status), orderTagColor(order.status), orderTagBg(order.status))
                            }
                        }
                        if (order.status in listOf("CREATED", "UNPAID", "PENDING")) {
                            Spacer(Modifier.height(8.dp))
                            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                                SecondaryButton("继续支付", onClick = {
                                    scope.launch {
                                        runCatching { repository.payOrder(order.id) }
                                            .onSuccess { context.toast("支付成功"); reload += 1 }
                                            .onFailure { context.toast(it.userMessage()) }
                                    }
                                })
                                SecondaryButton("取消", onClick = {
                                    scope.launch {
                                        runCatching { repository.cancelOrder(order.id) }
                                            .onSuccess { context.toast("已取消"); reload += 1 }
                                            .onFailure { context.toast(it.userMessage()) }
                                    }
                                })
                            }
                        }
                    }
                }
            }
        }
    }
}

private fun bizText(bizType: String?): String = when (bizType) {
    "EXAM" -> "考试订单"
    "PRACTICE" -> "练习订单"
    "CLASS" -> "班级订单"
    "VIP" -> "会员订单"
    else -> bizType ?: "订单"
}

private fun orderTagColor(status: String?): androidx.compose.ui.graphics.Color = when (status) {
    "PAID" -> Tokens.Success
    "CREATED", "UNPAID", "PENDING" -> Tokens.Warning
    "REFUNDED" -> Tokens.Danger
    else -> Tokens.TextSecondary
}

private fun orderTagBg(status: String?): androidx.compose.ui.graphics.Color = when (status) {
    "PAID" -> Tokens.SuccessSoft
    "CREATED", "UNPAID", "PENDING" -> Tokens.WarningSoft
    "REFUNDED" -> Tokens.DangerSoft
    else -> Tokens.SurfaceAlt
}

@Composable
fun NotificationScreen(repository: CandidateRepository, nav: AppNav) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val controller = rememberRemote("notifications") { repository.notifications() }
    PageScaffold(title = "消息通知", onBack = { nav.back() }, actions = {
        Text("全部已读", color = Tokens.Primary, fontSize = 13.sp, modifier = Modifier.padding(end = 16.dp).clickable {
            scope.launch {
                runCatching { repository.markAllNotificationsRead() }.onSuccess { controller.reload() }.onFailure { context.toast(it.userMessage()) }
            }
        })
    }) { padding ->
        AsyncContent(controller.state, onRetry = { controller.reload() }, emptyCheck = { it.isEmpty() }, emptyText = "暂无通知") { list: List<NotificationItem> ->
            Column(Modifier.padding(padding).fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp)) {
                list.forEach { item ->
                    SectionCard(Modifier.padding(vertical = 5.dp)) {
                        Row(Modifier.clickable {
                            if (!item.read) {
                                scope.launch {
                                    runCatching { repository.markNotificationRead(item.id) }
                                        .onSuccess { controller.reload() }
                                }
                            }
                            val link = item.linkUrl
                            if (!link.isNullOrBlank()) {
                                if (link.startsWith("http", true)) {
                                    runCatching {
                                        context.startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW, android.net.Uri.parse(link)))
                                    }
                                } else if (!nav.openPath(link)) {
                                    context.toast("暂不支持该链接")
                                }
                            }
                        }, verticalAlignment = Alignment.Top) {
                            Column(Modifier.weight(1f)) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    if (!item.read) Box(Modifier.size(7.dp).clip(RoundedCornerShape(4.dp)).background(Tokens.Danger))
                                    Spacer(Modifier.width(6.dp))
                                    Text(item.title, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f))
                                    item.type?.let { NotificationTypePill(it) }
                                    if (!item.linkUrl.isNullOrBlank()) {
                                        Text("›", fontSize = 18.sp, color = Tokens.TextTertiary)
                                    }
                                }
                                item.content?.let { Text(it, fontSize = 13.sp, color = Tokens.TextSecondary, maxLines = 3, overflow = TextOverflow.Ellipsis) }
                                item.createdAt?.let { Text(it, fontSize = 11.sp, color = Tokens.TextTertiary) }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun NotificationTypePill(type: String) {
    val (label, fg, bg) = when (type.uppercase()) {
        "APPEAL_RESULT" -> Triple("申诉", Tokens.Warning, Tokens.WarningSoft)
        "EXAM_PUBLISH" -> Triple("考试", Tokens.Primary, Tokens.PrimarySoft)
        "SYSTEM" -> Triple("系统", Tokens.Slate, Tokens.SlateSoft)
        else -> Triple("通知", Tokens.TextSecondary, Tokens.SurfaceAlt)
    }
    TagPill(label, fg, bg)
}

@Composable
fun CalendarScreen(repository: CandidateRepository, nav: AppNav) {
    val context = LocalContext.current
    val controller = rememberRemote("calendar") { repository.calendar() }
    var selectedDate by remember { mutableStateOf<String?>(null) }
    PageScaffold(title = "考试日历", onBack = { nav.back() }, actions = {
        val calendar = java.util.Calendar.getInstance()
        Text(
            "选择日期",
            color = Tokens.Primary,
            fontSize = 13.sp,
            fontWeight = FontWeight.Medium,
            modifier = Modifier.padding(end = 16.dp).clickable {
                val events = (controller.state as? UiState.Success)?.data.orEmpty()
                android.app.DatePickerDialog(
                    context,
                    { _, year, month, day ->
                        val date = "%04d-%02d-%02d".format(year, month + 1, day)
                        selectedDate = date
                        val count = events.count {
                            (it.date ?: "").startsWith(date) || (it.startTime ?: "").startsWith(date)
                        }
                        context.toast(if (count > 0) "$date 有 $count 场考试" else "$date 无考试安排")
                    },
                    calendar.get(java.util.Calendar.YEAR),
                    calendar.get(java.util.Calendar.MONTH),
                    calendar.get(java.util.Calendar.DAY_OF_MONTH)
                ).show()
            }
        )
    }) { padding ->
        AsyncContent(controller.state, onRetry = { controller.reload() }, emptyCheck = { it.isEmpty() }, emptyText = "暂无考试安排") { list: List<CalendarItem> ->
            Column(Modifier.padding(padding).fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp)) {
                val selected = selectedDate
                if (selected != null) {
                    Text(
                        "已选择 $selected，共 ${list.count { (it.date ?: "").startsWith(selected) || (it.startTime ?: "").startsWith(selected) }} 场考试",
                        fontSize = 12.sp,
                        color = Tokens.Primary,
                        modifier = Modifier.padding(bottom = 8.dp)
                    )
                }
                list.forEach { item ->
                    SectionCard(Modifier.padding(vertical = 5.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(Modifier.weight(1f)) {
                                Text(item.title, fontSize = 15.sp, fontWeight = FontWeight.Medium)
                                Text(listOfNotNull(item.date, item.startTime, item.endTime).joinToString(" "), fontSize = 12.sp, color = Tokens.TextSecondary)
                            }
                            item.type?.let { TagPill(it, Tokens.Primary, Tokens.PrimarySoft) }
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun AppealScreen(repository: CandidateRepository, nav: AppNav) {
    val controller = rememberRemote("appeals") { repository.appeals() }
    PageScaffold(title = "成绩申诉", onBack = { nav.back() }, actions = {
        Text(
            "去成绩页申诉",
            color = Tokens.Primary,
            fontSize = 13.sp,
            fontWeight = FontWeight.Medium,
            modifier = Modifier.padding(end = 16.dp).clickable { nav.scores() }
        )
    }) { padding ->
        Column(Modifier.padding(padding).fillMaxSize()) {
            Box(
                Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 10.dp)
                    .clip(RoundedCornerShape(10.dp)).background(Tokens.WarningSoft).padding(12.dp)
            ) {
                Text(
                    "如需申诉，请从“我的成绩”或“答题详情”中选择对应考试/题目发起，无需填写考试编号。",
                    fontSize = 12.sp,
                    color = Tokens.Warning,
                    lineHeight = 18.sp
                )
            }
            AsyncContent(
                controller.state,
                onRetry = { controller.reload() },
                emptyCheck = { it.isEmpty() },
                emptyText = "暂无申诉记录，可从成绩页发起申诉"
            ) { list ->
                Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 14.dp)) {
                    list.forEach { appeal ->
                        SectionCard(Modifier.padding(vertical = 5.dp)) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text(
                                    appeal.examName ?: "考试",
                                    fontSize = 15.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    modifier = Modifier.weight(1f)
                                )
                                val (label, fg, bg) = when (appeal.status) {
                                    "APPROVED" -> Triple("已通过", Tokens.Success, Tokens.SuccessSoft)
                                    "REJECTED" -> Triple("已驳回", Tokens.Danger, Tokens.DangerSoft)
                                    else -> Triple("待审核", Tokens.Warning, Tokens.WarningSoft)
                                }
                                TagPill(label, fg, bg)
                            }
                            Spacer(Modifier.height(6.dp))
                            Text(
                                appeal.questionNo?.let { "第 $it 题" } ?: "整场考试",
                                fontSize = 13.sp,
                                color = Tokens.Primary
                            )
                            if (!appeal.questionStem.isNullOrBlank()) {
                                Spacer(Modifier.height(6.dp))
                                HtmlText(appeal.questionStem, fontSizeSp = 13)
                            }
                            appeal.reason?.let {
                                Spacer(Modifier.height(6.dp))
                                Text(it, fontSize = 14.sp, color = Tokens.TextPrimary, lineHeight = 20.sp)
                            }
                            if (!appeal.reply.isNullOrBlank()) {
                                Spacer(Modifier.height(8.dp))
                                Box(
                                    Modifier.fillMaxWidth().clip(RoundedCornerShape(8.dp))
                                        .background(Color(0xFFF0F7FF)).padding(10.dp)
                                ) {
                                    Text("回复：${appeal.reply}", fontSize = 13.sp, color = Tokens.Primary, lineHeight = 19.sp)
                                }
                            }
                            appeal.createdAt?.let {
                                Spacer(Modifier.height(6.dp))
                                Text(it.replace("T", " ").take(16), fontSize = 11.sp, color = Tokens.TextTertiary)
                            }
                        }
                    }
                    Spacer(Modifier.height(20.dp))
                }
            }
        }
    }
}

@Composable
fun FaceScreen(repository: CandidateRepository, nav: AppNav) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var reload by remember { mutableIntStateOf(0) }
    var photoUrl by remember { mutableStateOf("") }
    var verifyPhotoUrl by remember { mutableStateOf("") }
    var examId by remember { mutableStateOf("") }
    var liveness by remember { mutableStateOf("PASS") }
    var uploading by remember { mutableStateOf(false) }

    val statusController = rememberRemote("face-$reload") { repository.faceStatus() }
    val logsController = rememberRemote("faceLogs-$reload") { repository.faceLogs() }

    fun upload(uri: android.net.Uri, onDone: (String) -> Unit) {
        scope.launch {
            uploading = true
            try {
                val file = java.io.File(context.cacheDir, "face_${System.currentTimeMillis()}.jpg")
                context.contentResolver.openInputStream(uri)?.use { input ->
                    file.outputStream().use { output -> input.copyTo(output) }
                }
                val resp = repository.faceUpload(file)
                onDone(resp.url)
                context.toast("照片已上传")
                file.delete()
            } catch (e: Exception) {
                context.toast(e.userMessage())
            } finally {
                uploading = false
            }
        }
    }

    val collectPicker = androidx.activity.compose.rememberLauncherForActivityResult(
        androidx.activity.result.contract.ActivityResultContracts.GetContent()
    ) { uri -> if (uri != null) upload(uri) { photoUrl = it } }
    val verifyPicker = androidx.activity.compose.rememberLauncherForActivityResult(
        androidx.activity.result.contract.ActivityResultContracts.GetContent()
    ) { uri -> if (uri != null) upload(uri) { verifyPhotoUrl = it } }

    PageScaffold(title = "人脸核验", onBack = { nav.back() }) { padding ->
        Column(Modifier.padding(padding).fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp)) {
            when (val s = statusController.state) {
                is UiState.Success -> SectionCard {
                    KeyValueRow("照片状态", s.data.photo?.status ?: if (s.data.collected) "已采集" else "未采集")
                    KeyValueRow("最近核验", s.data.latestVerify?.result ?: if (s.data.verified) "PASS" else "无")
                    KeyValueRow("是否必需", if (s.data.required) "是" else "否")
                    if (s.data.livenessRequired == true) KeyValueRow("活体检测", "需完成")
                    s.data.message?.let { Text(it, fontSize = 12.sp, color = Tokens.TextSecondary) }
                }
                is UiState.Error -> ErrorBanner(s.message)
                else -> LoadingState()
            }
            Spacer(Modifier.height(12.dp))
            SectionCard {
                Text("照片采集", fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                Spacer(Modifier.height(8.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    SecondaryButton(if (uploading) "上传中…" else "拍照/选择照片", onClick = { collectPicker.launch("image/*") }, enabled = !uploading)
                    SecondaryButton("提交采集", onClick = {
                        if (photoUrl.isBlank()) {
                            context.toast("请先上传照片")
                        } else {
                            scope.launch {
                                runCatching { repository.faceCollect(photoUrl) }
                                    .onSuccess { context.toast("已提交，等待审核"); reload += 1 }
                                    .onFailure { context.toast(it.userMessage()) }
                            }
                        }
                    })
                }
                if (photoUrl.isNotBlank()) {
                    Spacer(Modifier.height(8.dp))
                    coil.compose.AsyncImage(
                        model = photoUrl,
                        contentDescription = null,
                        modifier = Modifier.fillMaxWidth().height(160.dp).clip(RoundedCornerShape(10.dp)),
                        contentScale = androidx.compose.ui.layout.ContentScale.Crop
                    )
                }
            }
            Spacer(Modifier.height(12.dp))
            SectionCard {
                Text("考前核验", fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(
                    value = examId,
                    onValueChange = { examId = it },
                    label = { Text("考试 ID（可选）") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                Spacer(Modifier.height(8.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    SecondaryButton(if (uploading) "上传中…" else "现场拍照/选择照片", onClick = { verifyPicker.launch("image/*") }, enabled = !uploading)
                }
                if (verifyPhotoUrl.isNotBlank()) {
                    Spacer(Modifier.height(8.dp))
                    coil.compose.AsyncImage(
                        model = verifyPhotoUrl,
                        contentDescription = null,
                        modifier = Modifier.fillMaxWidth().height(160.dp).clip(RoundedCornerShape(10.dp)),
                        contentScale = androidx.compose.ui.layout.ContentScale.Crop
                    )
                }
                Spacer(Modifier.height(8.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text("活体检测", fontSize = 13.sp, color = Tokens.TextSecondary)
                    Spacer(Modifier.width(12.dp))
                    FilterChip(selected = liveness == "PASS", onClick = { liveness = "PASS" }, label = { Text("检测通过", fontSize = 12.sp) })
                    Spacer(Modifier.width(8.dp))
                    FilterChip(selected = liveness == "FAIL", onClick = { liveness = "FAIL" }, label = { Text("未通过", fontSize = 12.sp) })
                }
                Spacer(Modifier.height(8.dp))
                PrimaryButton("开始核验", onClick = {
                    scope.launch {
                        runCatching {
                            repository.faceVerify(FaceVerifyRequest(
                                photoUrl = verifyPhotoUrl.takeIf { it.isNotBlank() },
                                examId = examId.takeIf { it.isNotBlank() },
                                livenessStatus = liveness
                            ))
                        }.onSuccess { context.toast("已核验"); reload += 1 }
                            .onFailure { context.toast(it.userMessage()) }
                    }
                })
            }
            SectionTitle("核验记录")
            val logs = (logsController.state as? UiState.Success)?.data
            if (logs.isNullOrEmpty()) {
                EmptyState("暂无记录")
            } else {
                SectionCard {
                    logs.forEach { log ->
                        Row(Modifier.fillMaxWidth().padding(vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                            Column(Modifier.weight(1f)) {
                                Text(log.result ?: "-", fontSize = 13.sp)
                                Text(
                                    (log.verifiedAt ?: log.createdAt ?: "") +
                                        (if (!log.livenessStatus.isNullOrBlank()) " · 活体 ${log.livenessStatus}" else ""),
                                    fontSize = 11.sp, color = Tokens.TextSecondary
                                )
                            }
                            Text(log.similarity?.let { "${it}%" } ?: "-", fontSize = 13.sp, color = Tokens.Primary)
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun PointsScreen(repository: CandidateRepository, nav: AppNav) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var profile by remember { mutableStateOf<PointsProfile?>(null) }
    var logs by remember { mutableStateOf<List<PointsLog>>(emptyList()) }
    var total by remember { mutableLongStateOf(0L) }
    var pageNo by remember { mutableIntStateOf(1) }
    var loadingMore by remember { mutableStateOf(false) }
    var redeeming by remember { mutableStateOf(false) }
    var showConfirm by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    fun loadProfile() {
        scope.launch {
            runCatching { repository.pointsProfile() }
                .onSuccess { profile = it; error = null }
                .onFailure { error = it.userMessage() }
        }
    }

    fun loadLogs(reset: Boolean) {
        scope.launch {
            runCatching { repository.pointsLogs(pageNo, 20) }
                .onSuccess {
                    logs = if (reset) it.list else logs + it.list
                    total = it.total
                }
                .onFailure { context.toast(it.userMessage()) }
        }
    }

    LaunchedEffect(Unit) {
        loadProfile()
        loadLogs(true)
    }

    val redeem = profile?.redeem
    val balance = profile?.pointsBalance ?: 0
    val canRedeem = redeem?.enabled == true && balance >= (redeem.cost ?: 0)
    val redeemText = when {
        redeem?.enabled != true -> "暂未开放兑换"
        balance < (redeem.cost ?: 0) -> "积分不足"
        else -> "立即兑换 ${redeem.days ?: 0} 天${redeem.levelName ?: "会员"}"
    }

    PageScaffold(title = "我的积分", onBack = { nav.back() }, actions = {
        Text(
            "会员中心",
            color = Tokens.Primary,
            fontSize = 13.sp,
            fontWeight = FontWeight.Medium,
            modifier = Modifier.padding(end = 16.dp).clickable { nav.member() }
        )
    }) { padding ->
        Column(
            Modifier.padding(padding).fillMaxSize().verticalScroll(rememberScrollState()).padding(14.dp)
        ) {
            if (error != null) {
                ErrorBanner(error!!)
                Spacer(Modifier.height(10.dp))
                SecondaryButton("重试", onClick = { loadProfile(); loadLogs(true) })
            }
            Box(
                Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(16.dp))
                    .background(Tokens.PrimaryGradient)
                    .padding(18.dp)
            ) {
                Column {
                    Text("当前积分", fontSize = 13.sp, color = Color.White.copy(alpha = 0.85f))
                    Text("$balance", fontSize = 38.sp, fontWeight = FontWeight.Bold, color = Color.White)
                    Row(horizontalArrangement = Arrangement.spacedBy(18.dp)) {
                        Text("累计获得 ${profile?.totalEarned ?: 0}", fontSize = 12.sp, color = Color.White.copy(alpha = 0.85f))
                        Text("累计使用 ${profile?.totalSpent ?: 0}", fontSize = 12.sp, color = Color.White.copy(alpha = 0.85f))
                    }
                }
            }
            Spacer(Modifier.height(14.dp))
            SectionCard {
                Row(verticalAlignment = Alignment.Top) {
                    Column(Modifier.weight(1f)) {
                        Text("积分兑换会员", fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
                        Text(
                            redeem?.description ?: "暂无可兑换会员",
                            fontSize = 12.sp,
                            color = Tokens.TextSecondary
                        )
                    }
                    TagPill("${redeem?.cost ?: 0} 积分", Tokens.Warning, Tokens.WarningSoft)
                }
                Spacer(Modifier.height(12.dp))
                PrimaryButton(
                    redeemText,
                    onClick = { showConfirm = true },
                    enabled = canRedeem && !redeeming,
                    loading = redeeming
                )
            }
            SectionHeader(title = "积分规则")
            SectionCard {
                KeyValueRow("完成一次练习", "+${profile?.rules?.practiceComplete ?: 0} 积分")
                KeyValueRow("练习全部答对", "额外 +${profile?.rules?.practicePerfect ?: 0} 积分")
                KeyValueRow("每日练习积分上限", "${profile?.rules?.practiceDailyLimit ?: 0} 积分")
                Spacer(Modifier.height(6.dp))
                Text(
                    "积分可用于参加积分练习、兑换会员；积分明细可在下方查看。",
                    fontSize = 12.sp,
                    color = Tokens.TextSecondary,
                    lineHeight = 18.sp
                )
            }
            SectionHeader(title = "积分明细")
            SectionCard {
                if (logs.isEmpty()) EmptyState("暂无积分记录")
                logs.forEachIndexed { index, item ->
                    Row(Modifier.fillMaxWidth().padding(vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f)) {
                            Text(item.sourceName ?: "积分变动", fontSize = 14.sp, fontWeight = FontWeight.Medium)
                            Text(
                                (item.remark ?: "") + " · " + (item.createdAt ?: "").replace("T", " ").take(16),
                                fontSize = 11.sp,
                                color = Tokens.TextSecondary
                            )
                        }
                        Column(horizontalAlignment = Alignment.End) {
                            Text(
                                (if ((item.changeAmount ?: 0) >= 0) "+" else "") + "${item.changeAmount ?: 0}",
                                fontSize = 14.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = if ((item.changeAmount ?: 0) >= 0) Tokens.Success else Tokens.Danger
                            )
                            Text("余额 ${item.balanceAfter ?: 0}", fontSize = 11.sp, color = Tokens.TextTertiary)
                        }
                    }
                    if (index < logs.size - 1) DividerLine()
                }
                if (logs.size < total) {
                    Spacer(Modifier.height(10.dp))
                    SecondaryButton(
                        if (loadingMore) "加载中…" else "加载更多",
                        onClick = {
                            if (loadingMore) return@SecondaryButton
                            loadingMore = true
                            pageNo += 1
                            loadLogs(false)
                            loadingMore = false
                        },
                        modifier = Modifier.fillMaxWidth()
                    )
                }
            }
            Spacer(Modifier.height(20.dp))
        }
    }

    if (showConfirm) {
        AlertDialog(
            onDismissRequest = { showConfirm = false },
            title = { Text("确认兑换") },
            text = { Text("确认消耗 ${redeem?.cost ?: 0} 积分，兑换 ${redeem?.days ?: 0} 天${redeem?.levelName ?: "会员"}？") },
            confirmButton = {
                TextButton(onClick = {
                    showConfirm = false
                    scope.launch {
                        redeeming = true
                        runCatching { repository.redeemVipByPoints() }
                            .onSuccess {
                                context.toast("兑换成功")
                                pageNo = 1
                                loadProfile()
                                loadLogs(true)
                            }
                            .onFailure { context.toast(it.userMessage()) }
                        redeeming = false
                    }
                }) { Text("确认兑换") }
            },
            dismissButton = { TextButton(onClick = { showConfirm = false }) { Text("取消") } }
        )
    }
}

private fun deviceTypeText(type: String?): String = when (type?.uppercase()) {
    "MOBILE" -> "手机"
    "TABLET" -> "平板"
    "PC" -> "电脑"
    else -> "网页设备"
}

@Composable
fun DeviceScreen(
    repository: CandidateRepository,
    nav: AppNav,
    authVm: AuthViewModel,
    deviceId: String
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var reload by remember { mutableIntStateOf(0) }
    var devices by remember { mutableStateOf<List<DeviceItem>>(emptyList()) }
    var loading by remember { mutableStateOf(true) }
    var error by remember { mutableStateOf<String?>(null) }
    var pendingUnbind by remember { mutableStateOf<DeviceItem?>(null) }

    LaunchedEffect(reload) {
        loading = true
        runCatching { repository.devices() }
            .onSuccess { devices = it; error = null }
            .onFailure { error = it.userMessage() }
        loading = false
    }

    val currentDevice = devices.firstOrNull { it.current || it.deviceId == deviceId }
    val currentName = currentDevice?.deviceName ?: "当前 Android 设备"
    val currentType = currentDevice?.deviceType ?: "MOBILE"

    PageScaffold(title = "设备管理", onBack = { nav.back() }, actions = {
        Text(
            "刷新",
            color = Tokens.Primary,
            fontSize = 13.sp,
            fontWeight = FontWeight.Medium,
            modifier = Modifier.padding(end = 16.dp).clickable { reload += 1 }
        )
    }) { padding ->
        Column(
            Modifier.padding(padding).fillMaxSize().verticalScroll(rememberScrollState()).padding(14.dp)
        ) {
            Row(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).background(Color(0xFFEEF6FF))
                    .padding(horizontal = 14.dp, vertical = 12.dp)
            ) {
                Text("🛡", fontSize = 18.sp)
                Spacer(Modifier.width(10.dp))
                Column {
                    Text("登录自动绑定设备", fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Tokens.Primary)
                    Spacer(Modifier.height(4.dp))
                    Text(
                        "当前设备会在登录时自动登记，无需手动输入设备编号。如发现陌生设备，可将其解绑。",
                        fontSize = 12.sp,
                        color = Color(0xFF5B7A96),
                        lineHeight = 18.sp
                    )
                }
            }
            Spacer(Modifier.height(12.dp))
            Box(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(Tokens.PrimaryGradient).padding(16.dp)
            ) {
                Column {
                    Text("当前设备", fontSize = 12.sp, color = Color.White.copy(alpha = 0.85f))
                    Text(currentName, fontSize = 18.sp, fontWeight = FontWeight.SemiBold, color = Color.White)
                    Text("${deviceTypeText(currentType)} · 已自动绑定", fontSize = 12.sp, color = Color.White.copy(alpha = 0.85f))
                }
            }
            SectionHeader(title = "已绑定设备")
            if (loading) {
                LoadingState()
            } else if (error != null) {
                ErrorBanner(error!!)
                Spacer(Modifier.height(10.dp))
                SecondaryButton("重试", onClick = { reload += 1 })
            } else if (devices.isEmpty()) {
                EmptyState("暂无绑定设备，重新登录后会自动绑定")
            } else {
                devices.forEach { device ->
                    SectionCard(Modifier.padding(bottom = 10.dp), padding = 14.dp) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Box(
                                Modifier.size(44.dp).clip(RoundedCornerShape(12.dp)).background(Tokens.PrimarySoft),
                                contentAlignment = Alignment.Center
                            ) {
                                Text(
                                    when (device.deviceType?.uppercase()) {
                                        "MOBILE" -> "手机"
                                        "TABLET" -> "平板"
                                        else -> "电脑"
                                    },
                                    fontSize = 12.sp,
                                    color = Tokens.Primary
                                )
                            }
                            Spacer(Modifier.width(12.dp))
                            Column(Modifier.weight(1f)) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Text(device.deviceName ?: "我的设备", fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
                                    if (device.current) {
                                        Spacer(Modifier.width(6.dp))
                                        TagPill("当前设备", Tokens.Success, Tokens.SuccessSoft)
                                    }
                                    if (device.trusted == false) {
                                        Spacer(Modifier.width(6.dp))
                                        TagPill("未信任", Tokens.Warning, Tokens.WarningSoft)
                                    }
                                }
                                Text(
                                    "${deviceTypeText(device.deviceType)} · 最近登录 ${
                                        (device.lastLoginAt ?: "—").replace("T", " ").take(16)
                                    }" + ((device.loginCount ?: 0).takeIf { it > 0 }?.let { " · 登录 $it 次" } ?: ""),
                                    fontSize = 12.sp,
                                    color = Tokens.TextSecondary
                                )
                            }
                            Column(horizontalAlignment = Alignment.End) {
                                if (device.trusted == false) {
                                    SmallAction("信任", color = Tokens.Primary) {
                                        scope.launch {
                                            runCatching { repository.trustDevice(device.deviceId) }
                                                .onSuccess { devices = it; context.toast("已信任该设备") }
                                                .onFailure { context.toast(it.userMessage()) }
                                        }
                                    }
                                    Spacer(Modifier.height(6.dp))
                                }
                                SmallAction("解绑", color = Tokens.Danger) { pendingUnbind = device }
                            }
                        }
                    }
                }
            }
            Spacer(Modifier.height(20.dp))
        }
    }

    val target = pendingUnbind
    if (target != null) {
        AlertDialog(
            onDismissRequest = { pendingUnbind = null },
            title = { Text("解绑设备") },
            text = { Text("确认解绑「${target.deviceName ?: "该设备"}」？该设备上的登录状态将立即失效，下次登录会重新绑定。") },
            confirmButton = {
                TextButton(onClick = {
                    pendingUnbind = null
                    scope.launch {
                        runCatching { repository.unbindDevice(target.deviceId) }
                            .onSuccess { result ->
                                val isCurrent = (result as? kotlinx.serialization.json.JsonObject)
                                    ?.get("current")
                                    ?.let { (it as? kotlinx.serialization.json.JsonPrimitive)?.content?.toBoolean() } == true
                                if (isCurrent) {
                                    context.toast("已解绑，当前设备已退出登录")
                                    authVm.logout()
                                } else {
                                    context.toast("已解绑，该设备登录状态已清除")
                                    reload += 1
                                }
                            }
                            .onFailure { context.toast(it.userMessage()) }
                    }
                }) { Text("确认解绑", color = Tokens.Danger) }
            },
            dismissButton = { TextButton(onClick = { pendingUnbind = null }) { Text("取消") } }
        )
    }
}
