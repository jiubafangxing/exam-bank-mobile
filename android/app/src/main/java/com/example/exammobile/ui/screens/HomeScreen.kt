package com.example.exammobile.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AccountCircle
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Create
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.List
import androidx.compose.material.icons.filled.Notifications
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Send
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.example.exammobile.core.config.AppConfig
import com.example.exammobile.core.model.AppJson
import com.example.exammobile.core.model.HomeComponent
import com.example.exammobile.core.model.HomeItem
import com.example.exammobile.core.model.User
import com.example.exammobile.core.util.Formatters
import com.example.exammobile.data.CandidateRepository
import com.example.exammobile.ui.components.*
import com.example.exammobile.ui.navigation.AppNav
import com.example.exammobile.ui.navigation.Routes
import com.example.exammobile.ui.theme.Tokens
import com.example.exammobile.ui.util.rememberRemote
import kotlinx.coroutines.delay
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.decodeFromJsonElement
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

private data class QuickLink(
    val label: String,
    val icon: ImageVector,
    val path: String
)

private val QUICK_LINKS = listOf(
    QuickLink("我的考试", Icons.Filled.List, "/exams"),
    QuickLink("在线练习", Icons.Filled.Edit, "/practice"),
    QuickLink("错题集", Icons.Filled.Warning, "/wrong-questions"),
    QuickLink("班级", Icons.Filled.Person, "/classes"),
    QuickLink("考试组", Icons.Filled.CheckCircle, "/exam-groups"),
    QuickLink("排行榜", Icons.Filled.Star, "/rankings"),
    QuickLink("文章", Icons.Filled.Create, "/articles"),
    QuickLink("教师风采", Icons.Filled.AccountCircle, "/teachers")
)

@Composable
fun HomeScreen(repository: CandidateRepository, nav: AppNav, user: User? = null) {
    val context = LocalContext.current
    val controller = rememberRemote("home") { repository.home() }
    val now = Calendar.getInstance()
    val greeting = Formatters.greeting(now.get(Calendar.HOUR_OF_DAY))
    val displayName = user?.realName?.takeIf { it.isNotBlank() } ?: user?.username?.takeIf { it.isNotBlank() } ?: "同学"
    val dateText = "${now.get(Calendar.MONTH) + 1}月${now.get(Calendar.DAY_OF_MONTH)}日 · ${
        listOf("周日", "周一", "周二", "周三", "周四", "周五", "周六")[now.get(Calendar.DAY_OF_WEEK) - 1]
    }"

    fun openExternal(url: String) {
        if (url.isBlank()) return
        runCatching {
            context.startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW, android.net.Uri.parse(url)))
        }
    }

    fun openPath(path: String) {
        val normalized = path.substringBefore('?')
        when {
            normalized.startsWith("/exams") -> nav.tab(Routes.EXAMS)
            normalized.startsWith("/practice") -> nav.tab(Routes.PRACTICE)
            normalized.startsWith("/wrong-questions") -> nav.wrong()
            normalized.startsWith("/classes") -> nav.tab(Routes.CLASSES)
            normalized.startsWith("/exam-groups") -> nav.examGroups()
            normalized.startsWith("/rankings") -> nav.ranking()
            normalized.startsWith("/articles/") -> nav.articleDetail(normalized.removePrefix("/articles/"))
            normalized.startsWith("/articles") -> nav.articles()
            normalized.startsWith("/teachers") -> nav.teachers()
            normalized.startsWith("/notifications") -> nav.notifications()
            normalized.startsWith("/member") -> nav.member()
            normalized.startsWith("/profile") -> nav.tab(Routes.PROFILE)
        }
    }

    fun openLink(item: HomeItem) {
        val path = item.path.orEmpty()
        val url = item.url.orEmpty()
        if (path.isNotBlank()) openPath(path) else if (url.isNotBlank()) openExternal(url)
    }

    fun openItem(type: String, item: HomeItem) {
        when (type.uppercase()) {
            "ARTICLE" -> item.id?.let { nav.articleDetail(it) } ?: nav.articles()
            "HOT_EXAM" -> nav.tab(Routes.EXAMS)
            "CLASS_RECOMMEND" -> nav.tab(Routes.CLASSES)
            "TEACHER" -> nav.teachers()
            "NOTICE" -> {
                val link = item.linkUrl ?: item.url
                if (!link.isNullOrBlank()) {
                    if (link.startsWith("http", true)) openExternal(link) else openPath(link)
                } else nav.notifications()
            }
        }
    }

    PageScaffold(title = "首页", actions = {
        Text(
            "我的考试",
            color = Tokens.Primary,
            fontSize = 13.sp,
            fontWeight = FontWeight.Medium,
            modifier = Modifier.padding(end = 16.dp).clickable { nav.tab(Routes.EXAMS) }
        )
    }) { padding ->
        Column(
            Modifier.padding(padding).fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = PagePadding, vertical = 10.dp)
        ) {
            GradientHero {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Text(dateText, fontSize = 12.sp, color = Tokens.TextSecondary)
                    Spacer(Modifier.weight(1f))
                    Box(
                        Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(Tokens.PrimarySoft)
                            .padding(horizontal = 10.dp, vertical = 4.dp)
                    ) {
                        Text("在线考试平台", fontSize = 11.sp, color = Tokens.PrimaryDark)
                    }
                }
                Spacer(Modifier.height(10.dp))
                Text("$greeting，$displayName", fontSize = 24.sp, fontWeight = FontWeight.Bold, color = Tokens.TextPrimary)
                Spacer(Modifier.height(6.dp))
                Text("今天也要稳稳拿下每一道题", fontSize = 13.sp, color = Tokens.TextSecondary)
                Spacer(Modifier.height(16.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Box(
                        Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .background(Tokens.Primary)
                            .clickable { nav.tab(Routes.EXAMS) }
                            .padding(horizontal = 18.dp, vertical = 10.dp)
                    ) {
                        Text("进入我的考试", fontSize = 13.sp, fontWeight = FontWeight.Bold, color = Tokens.OnPrimary)
                    }
                    Box(
                        Modifier
                            .clip(RoundedCornerShape(999.dp))
                            .border(1.dp, Tokens.PrimaryLine, RoundedCornerShape(999.dp))
                            .clickable { nav.tab(Routes.PRACTICE) }
                            .padding(horizontal = 18.dp, vertical = 10.dp)
                    ) {
                        Text("继续练习", fontSize = 13.sp, fontWeight = FontWeight.Medium, color = Tokens.PrimaryDark)
                    }
                }
            }

            val components = (controller.state as? com.example.exammobile.core.util.UiState.Success)?.data.orEmpty()
            val hasNav = components.any { it.componentType.uppercase() == "NAV" }

            controller.state.let { state ->
                when (state) {
                    is com.example.exammobile.core.util.UiState.Loading, is com.example.exammobile.core.util.UiState.Idle ->
                        LoadingState()
                    is com.example.exammobile.core.util.UiState.Error -> {
                        Spacer(Modifier.height(12.dp))
                        ErrorBanner(state.message)
                        Spacer(Modifier.height(10.dp))
                        SecondaryButton("重试", onClick = { controller.reload() })
                    }
                    is com.example.exammobile.core.util.UiState.Success -> {
                        components.forEach { component ->
                            when (component.componentType.uppercase()) {
                                "BANNER" -> BannerSection(component, onOpen = { openLink(it) })
                                "NAV" -> NavSection(component, onOpen = { openLink(it) })
                                "NOTICE" -> NoticeSection(component, onOpen = { openItem("NOTICE", it) })
                                "HOT_EXAM" -> HotExamSection(component, onAll = { nav.tab(Routes.EXAMS) }, onOpen = { nav.tab(Routes.EXAMS) })
                                "ARTICLE", "TEACHER", "CLASS_RECOMMEND" -> ContentSection(
                                    component,
                                    onMore = {
                                        when (component.componentType.uppercase()) {
                                            "TEACHER" -> nav.teachers()
                                            "CLASS_RECOMMEND" -> nav.tab(Routes.CLASSES)
                                            else -> nav.articles()
                                        }
                                    },
                                    onOpen = { item -> openItem(component.componentType, item) }
                                )
                            }
                        }
                    }
                }
            }

            if (!hasNav) {
                SectionHeader(title = "快捷入口")
                SectionCard(padding = 12.dp) {
                    QUICK_LINKS.chunked(4).forEachIndexed { rowIndex, row ->
                        Row(Modifier.fillMaxWidth().padding(vertical = 6.dp)) {
                            row.forEachIndexed { colIndex, link ->
                                val palette = Tokens.palette(rowIndex * 4 + colIndex)
                                Column(
                                    Modifier.weight(1f).clip(RoundedCornerShape(16.dp))
                                        .clickable { openPath(link.path) }
                                        .padding(vertical = 4.dp),
                                    horizontalAlignment = Alignment.CenterHorizontally
                                ) {
                                    IconTile(link.icon, palette.color, palette.bg, size = 44.dp, iconSize = 22.dp)
                                    Spacer(Modifier.height(7.dp))
                                    Text(link.label, fontSize = 12.sp, color = Tokens.TextPrimary, maxLines = 1)
                                }
                            }
                            repeat(4 - row.size) { Spacer(Modifier.weight(1f)) }
                        }
                    }
                }
            }

            if (AppConfig.registrationUrl.isNotBlank()) {
                SectionCard(Modifier.padding(top = 12.dp)) {
                    Row(
                        Modifier.fillMaxWidth().clickable {
                            val url = AppConfig.registrationUrl.trimEnd('/') + "/campaigns"
                            openExternal(url)
                        },
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        IconTile(Icons.Filled.Send, Tokens.Amber, Tokens.AmberSoft)
                        Spacer(Modifier.width(12.dp))
                        Column(Modifier.weight(1f)) {
                            Text("考试报名", fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = Tokens.TextPrimary)
                            Text("查看招录公告、岗位与报名进度", fontSize = 12.sp, color = Tokens.TextSecondary)
                        }
                        Icon(Icons.Filled.KeyboardArrowRight, contentDescription = null, tint = Tokens.TextTertiary)
                    }
                }
            }

            if (controller.state is com.example.exammobile.core.util.UiState.Success && components.isEmpty()) {
                EmptyState("暂无首页内容")
            }
            Spacer(Modifier.height(20.dp))
        }
    }
}

private fun iconFor(label: String): ImageVector = when {
    label.contains("考试组") -> Icons.Filled.CheckCircle
    label.contains("错题") -> Icons.Filled.Warning
    label.contains("练习") -> Icons.Filled.Edit
    label.contains("班级") -> Icons.Filled.Person
    label.contains("排行") -> Icons.Filled.Star
    label.contains("文章") || label.contains("内容") -> Icons.Filled.Create
    label.contains("教师") -> Icons.Filled.AccountCircle
    label.contains("通知") -> Icons.Filled.Notifications
    label.contains("考试") -> Icons.Filled.List
    else -> Icons.Filled.KeyboardArrowRight
}

private fun componentItems(component: HomeComponent): List<HomeItem> {
    val config = component.config as? JsonObject ?: return component.items
    val array = config["items"] as? JsonArray ?: return component.items
    return runCatching {
        AppJson.decodeFromJsonElement(ListSerializer(HomeItem.serializer()), array)
    }.getOrDefault(component.items)
}

@Composable
private fun BannerSection(component: HomeComponent, onOpen: (HomeItem) -> Unit) {
    val banners = componentItems(component)
    if (banners.isEmpty()) return
    val pagerState = rememberPagerState(pageCount = { banners.size })
    LaunchedEffect(banners.size) {
        if (banners.size <= 1) return@LaunchedEffect
        while (true) {
            delay(4500)
            val next = (pagerState.currentPage + 1) % banners.size
            pagerState.animateScrollToPage(next)
        }
    }
    Spacer(Modifier.height(12.dp))
    HorizontalPager(
        state = pagerState,
        modifier = Modifier.fillMaxWidth().height(164.dp).clip(RoundedCornerShape(18.dp)),
        pageSpacing = 8.dp
    ) { page ->
        val item = banners[page]
        Box(
            Modifier
                .fillMaxSize()
                .clip(RoundedCornerShape(18.dp))
                .background(Tokens.SurfaceAlt)
                .clickable { onOpen(item) }
        ) {
            AsyncImage(
                model = item.imageUrl ?: item.coverUrl,
                contentDescription = item.title ?: item.name,
                modifier = Modifier.fillMaxSize(),
                contentScale = ContentScale.Crop
            )
            Box(
                Modifier.fillMaxSize().background(
                    Brush.horizontalGradient(
                        listOf(Color(0x80081426), Color(0x14081426), Color.Transparent)
                    )
                )
            )
            Column(Modifier.align(Alignment.BottomStart).padding(18.dp)) {
                Box(
                    Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(Color.White.copy(alpha = 0.20f))
                        .padding(horizontal = 9.dp, vertical = 3.dp)
                ) {
                    Text(item.tag ?: "推荐", fontSize = 11.sp, color = Color.White)
                }
                Spacer(Modifier.height(7.dp))
                Text(
                    item.title ?: item.name ?: "",
                    fontSize = 20.sp,
                    fontWeight = FontWeight.Bold,
                    color = Color.White,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
                val summary = item.summary ?: item.intro ?: item.description
                if (!summary.isNullOrBlank()) {
                    Spacer(Modifier.height(4.dp))
                    Text(summary, fontSize = 12.sp, color = Color.White.copy(alpha = 0.9f), maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
            }
        }
    }
}

@Composable
private fun NavSection(component: HomeComponent, onOpen: (HomeItem) -> Unit) {
    val items = componentItems(component)
    if (items.isEmpty()) return
    SectionCard(padding = 12.dp) {
        items.chunked(4).forEachIndexed { rowIndex, row ->
            Row(Modifier.fillMaxWidth().padding(vertical = 8.dp)) {
                row.forEachIndexed { colIndex, item ->
                    val palette = Tokens.palette(rowIndex * 4 + colIndex)
                    val label = item.label ?: item.name ?: item.title ?: "入口"
                    Column(
                        Modifier.weight(1f).clip(RoundedCornerShape(15.dp))
                            .clickable { onOpen(item) }
                            .padding(vertical = 2.dp),
                        horizontalAlignment = Alignment.CenterHorizontally
                    ) {
                        IconTile(iconFor(label), palette.color, palette.bg, size = 44.dp, iconSize = 22.dp)
                        Spacer(Modifier.height(7.dp))
                        Text(label, fontSize = 12.sp, color = Tokens.TextPrimary, maxLines = 1)
                    }
                }
                repeat(4 - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
}

@Composable
private fun NoticeSection(component: HomeComponent, onOpen: (HomeItem) -> Unit) {
    val item = componentItems(component).firstOrNull() ?: return
    SectionCard(Modifier.padding(top = 12.dp)) {
        Row(
            Modifier.fillMaxWidth().clickable { onOpen(item) },
            verticalAlignment = Alignment.CenterVertically
        ) {
            Box(
                Modifier.size(34.dp).clip(RoundedCornerShape(11.dp)).background(Color(0xFFFFF1D6)),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Filled.Notifications, contentDescription = null, tint = Tokens.Amber, modifier = Modifier.size(17.dp))
            }
            Spacer(Modifier.width(10.dp))
            Text(
                item.title ?: item.name ?: "公告通知",
                fontSize = 13.sp,
                color = Color(0xFF7C4A03),
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.weight(1f)
            )
            Text("查看", fontSize = 12.sp, color = Tokens.Amber)
            Icon(Icons.Filled.KeyboardArrowRight, contentDescription = null, tint = Tokens.Amber, modifier = Modifier.size(18.dp))
        }
    }
}

@Composable
private fun HotExamSection(component: HomeComponent, onAll: () -> Unit, onOpen: (HomeItem) -> Unit) {
    val items = componentItems(component)
    if (items.isEmpty()) return
    SectionHeader(title = component.title ?: "热门考试", actionLabel = "全部考试", onAction = onAll)
    LazyRow(horizontalArrangement = Arrangement.spacedBy(12.dp), modifier = Modifier.padding(bottom = 2.dp)) {
        items(items) { item ->
            Column(
                Modifier
                    .width(220.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(Tokens.Surface)
                    .clickable { onOpen(item) }
                    .padding(14.dp)
            ) {
                Box(
                    Modifier.clip(RoundedCornerShape(999.dp)).background(Tokens.PrimarySoft)
                        .padding(horizontal = 8.dp, vertical = 3.dp)
                ) {
                    Text(hotExamStatus(item.attemptStatus), fontSize = 11.sp, color = Tokens.Primary)
                }
                Spacer(Modifier.height(9.dp))
                Text(
                    item.title ?: item.name ?: "",
                    fontSize = 15.sp,
                    fontWeight = FontWeight.SemiBold,
                    color = Tokens.TextPrimary,
                    minLines = 2,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis
                )
                Spacer(Modifier.height(6.dp))
                Text(formatEpochText(item.startEpochMillis), fontSize = 12.sp, color = Tokens.TextSecondary)
                Text(hotExamDuration(item.durationSeconds), fontSize = 12.sp, color = Tokens.TextSecondary)
            }
        }
    }
}

private fun hotExamStatus(status: String?): String = when (status) {
    "IN_PROGRESS" -> "进行中"
    "SUBMITTED" -> "已交卷"
    "GRADED" -> "已出分"
    "ASSIGNED" -> "待参加"
    else -> "待参加"
}

private fun formatEpochText(value: String?): String {
    val millis = value?.toLongOrNull() ?: return "时间待定"
    return runCatching {
        SimpleDateFormat("M月d日 HH:mm", Locale.CHINA).format(Date(millis))
    }.getOrDefault("时间待定")
}

private fun hotExamDuration(seconds: Int?): String =
    if (seconds == null || seconds <= 0) "时长待定" else "${Math.round(seconds / 60.0)} 分钟"

@Composable
private fun ContentSection(
    component: HomeComponent,
    onMore: () -> Unit,
    onOpen: (HomeItem) -> Unit
) {
    val items = componentItems(component)
    if (items.isEmpty()) return
    SectionHeader(title = component.title ?: "精选内容", actionLabel = "查看更多", onAction = onMore)
    SectionCard(padding = 14.dp) {
        items.forEachIndexed { index, item ->
            Row(
                Modifier.fillMaxWidth().clickable { onOpen(item) }.padding(vertical = 9.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                if (!item.coverUrl.isNullOrBlank() || !item.avatarUrl.isNullOrBlank()) {
                    AsyncImage(
                        model = item.coverUrl ?: item.avatarUrl,
                        contentDescription = null,
                        modifier = Modifier.size(64.dp).clip(RoundedCornerShape(12.dp)),
                        contentScale = ContentScale.Crop
                    )
                } else {
                    val palette = Tokens.palette(index)
                    IconTile(iconFor(item.title ?: item.name ?: component.title ?: ""), palette.color, palette.bg, size = 64.dp, iconSize = 24.dp)
                }
                Spacer(Modifier.width(12.dp))
                Column(Modifier.weight(1f)) {
                    Text(
                        item.title ?: item.name ?: "",
                        fontSize = 15.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = Tokens.TextPrimary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    val sub = item.summary ?: item.intro ?: item.description
                    if (!sub.isNullOrBlank()) {
                        Spacer(Modifier.height(3.dp))
                        Text(sub, fontSize = 12.sp, color = Tokens.TextSecondary, maxLines = 2, overflow = TextOverflow.Ellipsis)
                    }
                    val time = item.publishAt ?: item.createdAt
                    if (!time.isNullOrBlank()) {
                        Spacer(Modifier.height(4.dp))
                        Text(time.replace("T", " ").take(16), fontSize = 11.sp, color = Tokens.TextTertiary)
                    }
                }
                Icon(Icons.Filled.KeyboardArrowRight, contentDescription = null, tint = Tokens.TextTertiary)
            }
            if (index < items.size - 1) DividerLine()
        }
    }
}
