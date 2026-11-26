package com.example.exammobile.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.FilterChip
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.example.exammobile.data.CandidateRepository
import com.example.exammobile.ui.components.*
import com.example.exammobile.ui.navigation.AppNav
import com.example.exammobile.ui.theme.Tokens
import com.example.exammobile.ui.util.rememberRemote

private fun formatContentTime(value: String?): String =
    if (value.isNullOrBlank()) "-" else value.replace("T", " ").take(16)

@Composable
fun ArticleListScreen(repository: CandidateRepository, nav: AppNav) {
    var keyword by remember { mutableStateOf("") }
    var categoryId by remember { mutableStateOf("") }
    val categoriesController = rememberRemote("article-categories") { repository.articleCategories() }
    val controller = rememberRemote("articles-$keyword-$categoryId") {
        repository.articles(buildMap {
            if (keyword.isNotBlank()) put("keyword", keyword.trim())
            if (categoryId.isNotBlank()) put("categoryId", categoryId)
            put("limit", "50")
        })
    }
    PageScaffold(title = "文章中心", onBack = { nav.back() }) { padding ->
        Column(Modifier.padding(padding).fillMaxSize()) {
            Column(Modifier.padding(horizontal = 14.dp, vertical = 8.dp)) {
                OutlinedTextField(
                    value = keyword,
                    onValueChange = { keyword = it },
                    placeholder = { Text("搜索文章", fontSize = 13.sp) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(999.dp),
                    colors = OutlinedTextFieldDefaults.colors(
                        focusedBorderColor = Tokens.Primary,
                        unfocusedBorderColor = Tokens.Border,
                        unfocusedContainerColor = Tokens.SurfaceAlt.copy(alpha = 0.5f)
                    )
                )
                Spacer(Modifier.height(10.dp))
                val categories = (categoriesController.state as? com.example.exammobile.core.util.UiState.Success)?.data.orEmpty()
                Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    FilterChip(
                        selected = categoryId.isBlank(),
                        onClick = { categoryId = "" },
                        label = { Text("全部", fontSize = 12.sp) }
                    )
                    categories.forEach { category ->
                        FilterChip(
                            selected = categoryId == category.id,
                            onClick = { categoryId = category.id },
                            label = { Text(category.name, fontSize = 12.sp) }
                        )
                    }
                }
            }
            AsyncContent(controller.state, onRetry = { controller.reload() }, emptyCheck = { it.isEmpty() }, emptyText = "暂无文章") { list ->
                Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 14.dp, vertical = 6.dp)) {
                    list.forEach { article ->
                        SectionCard(Modifier.padding(vertical = 6.dp), padding = 14.dp) {
                            Row(Modifier.clickable { nav.articleDetail(article.id) }, verticalAlignment = Alignment.CenterVertically) {
                                if (!article.coverUrl.isNullOrBlank()) {
                                    AsyncImage(
                                        model = article.coverUrl,
                                        contentDescription = null,
                                        modifier = Modifier.size(96.dp, 72.dp).clip(RoundedCornerShape(10.dp)),
                                        contentScale = ContentScale.Crop
                                    )
                                    Spacer(Modifier.width(12.dp))
                                }
                                Column(Modifier.weight(1f)) {
                                    Text(article.title, fontSize = 16.sp, fontWeight = FontWeight.SemiBold, maxLines = 2, overflow = TextOverflow.Ellipsis)
                                    if (!article.summary.isNullOrBlank()) {
                                        Spacer(Modifier.height(4.dp))
                                        Text(article.summary, fontSize = 12.sp, color = Tokens.TextSecondary, maxLines = 2, overflow = TextOverflow.Ellipsis)
                                    }
                                    Spacer(Modifier.height(6.dp))
                                    Text(
                                        "${formatContentTime(article.publishAt ?: article.createdAt)} · 浏览 ${article.viewCount ?: 0}",
                                        fontSize = 11.sp,
                                        color = Tokens.TextTertiary
                                    )
                                }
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
fun ArticleDetailScreen(repository: CandidateRepository, articleId: String, nav: AppNav) {
    val controller = rememberRemote(articleId) { repository.article(articleId) }
    PageScaffold(title = "文章详情", onBack = { nav.back() }) { padding ->
        AsyncContent(controller.state, onRetry = { controller.reload() }) { article ->
            Column(Modifier.padding(padding).fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp)) {
                Text(article.title, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = Tokens.TextPrimary)
                Spacer(Modifier.height(8.dp))
                Text(
                    "${article.author ?: "平台"} · ${formatContentTime(article.publishAt ?: article.createdAt)} · 浏览 ${article.viewCount ?: 0}",
                    fontSize = 12.sp,
                    color = Tokens.TextSecondary
                )
                if (!article.coverUrl.isNullOrBlank()) {
                    Spacer(Modifier.height(12.dp))
                    AsyncImage(
                        model = article.coverUrl,
                        contentDescription = null,
                        modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)),
                        contentScale = ContentScale.FillWidth
                    )
                }
                Spacer(Modifier.height(14.dp))
                RichContentView(article.content ?: article.summary ?: "暂无内容", fontSizeSp = 15)
            }
        }
    }
}

@Composable
fun TeacherScreen(repository: CandidateRepository, nav: AppNav) {
    val controller = rememberRemote("teachers") { repository.showcaseTeachers() }
    PageScaffold(title = "教师风采", onBack = { nav.back() }) { padding ->
        AsyncContent(controller.state, onRetry = { controller.reload() }, emptyCheck = { it.isEmpty() }, emptyText = "暂无教师风采") { list ->
            Column(Modifier.padding(padding).fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp)) {
                list.forEach { teacher ->
                    SectionCard(Modifier.padding(vertical = 6.dp)) {
                        Row(verticalAlignment = Alignment.Top) {
                            AsyncImage(
                                model = teacher.avatarUrl,
                                contentDescription = teacher.name,
                                modifier = Modifier.size(64.dp).clip(RoundedCornerShape(32.dp)).background(Tokens.SurfaceAlt),
                                contentScale = ContentScale.Crop
                            )
                            Spacer(Modifier.width(14.dp))
                            Column(Modifier.weight(1f)) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Text(teacher.name, fontSize = 16.sp, fontWeight = FontWeight.Bold)
                                    if (!teacher.title.isNullOrBlank()) {
                                        Spacer(Modifier.width(6.dp))
                                        Text(teacher.title, fontSize = 12.sp, color = Tokens.TextSecondary)
                                    }
                                }
                                Text(
                                    (teacher.subject ?: "教师") + (teacher.orgName?.let { " · $it" } ?: ""),
                                    fontSize = 12.sp,
                                    color = Tokens.TextSecondary
                                )
                                Spacer(Modifier.height(6.dp))
                                Text(teacher.intro ?: "暂无简介", fontSize = 13.sp, color = Tokens.TextPrimary, lineHeight = 20.sp)
                            }
                        }
                    }
                }
            }
        }
    }
}
