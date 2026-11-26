package com.example.exammobile.ui.components

import android.media.MediaPlayer
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.example.exammobile.core.model.AppJson
import com.example.exammobile.core.model.Question
import com.example.exammobile.core.model.QuestionGroupView
import com.example.exammobile.ui.theme.Tokens
import com.example.exammobile.ui.util.isAdvanced
import com.example.exammobile.ui.util.isChoice
import com.example.exammobile.ui.util.kindText
import com.example.exammobile.ui.util.typeText
import com.example.exammobile.ui.viewmodel.LocalAnswer
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.builtins.serializer
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray

private val INLINE_KINDS = setOf(
    "CLOZE", "SEVEN_OUT_OF_FIVE", "WORD_BANK", "GRAMMAR_FILL", "MULTI_BLANK"
)

private data class InlinePart(val text: String, val blank: Int?)

@Composable
fun CompositeQuestionView(
    number: Int,
    group: QuestionGroupView,
    questions: List<Question>,
    answers: Map<String, LocalAnswer>,
    saveStatus: Map<String, String>,
    onUpdate: (Question, String?, String) -> Unit
) {
    val material = group.material.orEmpty()
    val format = group.materialFormat.uppercase().ifBlank { "HTML" }
    val audioUrl = group.capabilities?.audioUrl
        ?: material.trim().takeIf { format == "AUDIO" && it.startsWith("http") }
    val imageUrl = group.capabilities?.imageUrl
        ?: material.trim().takeIf { format == "IMAGE" && it.startsWith("http") }
    val showMaterial = material.isNotBlank() &&
        (audioUrl != null || imageUrl != null || format in listOf("HTML", "TEXT", "MIXED"))
    val parts = remember(material) { parseInlineParts(material) }
    val inlineMode = group.kind in INLINE_KINDS && parts.any { it.blank != null }

    SectionCard {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text("第 $number 题", fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Tokens.TextPrimary)
            Spacer(Modifier.width(8.dp))
            TagPill(group.title.ifBlank { kindText(group.kind) }, Tokens.Sky, Tokens.SkySoft)
            Spacer(Modifier.weight(1f))
            Text(groupSaveText(questions, saveStatus), fontSize = 11.sp, color = Tokens.TextTertiary)
        }

        if (showMaterial) {
            Spacer(Modifier.height(12.dp))
            Column(
                Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(10.dp))
                    .background(Color(0xFFF8FAFC))
                    .border(1.dp, Tokens.Border, RoundedCornerShape(10.dp))
                    .padding(12.dp)
            ) {
                if (group.title.isNotBlank()) {
                    Text(group.title, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Tokens.TextPrimary)
                    Spacer(Modifier.height(6.dp))
                }
                when {
                    audioUrl != null -> AudioMaterial(audioUrl)
                    imageUrl != null -> AsyncImage(
                        model = imageUrl,
                        contentDescription = "题组材料",
                        modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(8.dp)),
                        contentScale = ContentScale.FillWidth
                    )
                    else -> RichContentView(material, fontSizeSp = 15)
                }
            }
        }

        if (inlineMode) {
            InlineBlanks(parts, questions, answers, onUpdate)
        } else {
            questions.forEachIndexed { index, question ->
                SubQuestion(index + 1, question, answers[question.paperQuestionId] ?: LocalAnswer(), onUpdate)
            }
        }
    }
}

private fun groupSaveText(questions: List<Question>, status: Map<String, String>): String {
    val statuses = questions.map { status[it.paperQuestionId] }
    return when {
        statuses.any { it == "saving" } -> "保存中"
        statuses.any { it == "error" } -> "保存失败"
        statuses.isNotEmpty() && statuses.all { it == "saved" } -> "已保存"
        else -> "待保存"
    }
}

private fun parseInlineParts(material: String): List<InlinePart> {
    val plain = material
        .replace(Regex("(?is)<!--[\\s\\S]*?-->"), "")
        .replace(Regex("(?is)<[^>]+>"), " ")
        .replace(Regex("\\s+"), " ")
        .trim()
    val parts = mutableListOf<InlinePart>()
    val regex = Regex("\\{\\{\\s*(\\d+)\\s*}}")
    var last = 0
    regex.findAll(plain).forEach { match ->
        if (match.range.first > last) parts += InlinePart(plain.substring(last, match.range.first), null)
        parts += InlinePart("", (match.groupValues[1].toIntOrNull() ?: 1) - 1)
        last = match.range.last + 1
    }
    if (last < plain.length) parts += InlinePart(plain.substring(last), null)
    return parts
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun InlineBlanks(
    parts: List<InlinePart>,
    questions: List<Question>,
    answers: Map<String, LocalAnswer>,
    onUpdate: (Question, String?, String) -> Unit
) {
    Column {
        androidx.compose.foundation.layout.FlowRow(
            horizontalArrangement = Arrangement.spacedBy(2.dp),
            verticalArrangement = Arrangement.spacedBy(6.dp),
            modifier = Modifier.fillMaxWidth()
        ) {
            parts.forEach { part ->
                if (part.blank == null) {
                    if (part.text.isNotBlank()) {
                        Text(part.text, fontSize = 16.sp, lineHeight = 30.sp, color = Tokens.TextPrimary)
                    }
                } else {
                    val question = questions.getOrNull(part.blank)
                    if (question != null) {
                        InlineBlankControl(question, answers[question.paperQuestionId] ?: LocalAnswer(), onUpdate)
                    }
                }
            }
        }
        val hints = questions.mapIndexedNotNull { index, question ->
            question.stem.takeIf { it.isNotBlank() }?.let { (index + 1) to it }
        }
        if (hints.isNotEmpty()) {
            Spacer(Modifier.height(12.dp))
            DividerLine()
            Spacer(Modifier.height(10.dp))
            hints.forEach { (no, stem) ->
                Row(Modifier.fillMaxWidth().padding(vertical = 3.dp)) {
                    Text("第 $no 空", fontSize = 12.sp, color = Tokens.Sky)
                    Spacer(Modifier.width(8.dp))
                    HtmlText(stem, fontSizeSp = 13)
                }
            }
        }
    }
}

@Composable
private fun InlineBlankControl(
    question: Question,
    answer: LocalAnswer,
    onUpdate: (Question, String?, String) -> Unit
) {
    val type = question.type.ifBlank { question.typeCode.orEmpty() }
    if (type == "FILL") {
        val value = firstArrayValue(answer.answerJson)
        OutlinedTextField(
            value = value,
            onValueChange = { onUpdate(question, buildJsonArray { add(JsonPrimitive(it)) }.toString(), "") },
            singleLine = true,
            placeholder = { Text("填写答案", fontSize = 12.sp) },
            modifier = Modifier.width(120.dp),
            shape = RoundedCornerShape(6.dp),
            textStyle = LocalTextStyle.current.copy(fontSize = 14.sp),
            colors = OutlinedTextFieldDefaults.colors(
                focusedBorderColor = Tokens.Primary,
                unfocusedBorderColor = Tokens.BorderStrong
            )
        )
    } else {
        val selected = firstArrayValue(answer.answerJson)
        var expanded by remember { mutableStateOf(false) }
        Box {
            Row(
                Modifier
                    .clip(RoundedCornerShape(6.dp))
                    .border(1.dp, Tokens.BorderStrong, RoundedCornerShape(6.dp))
                    .background(Tokens.Surface)
                    .clickable { expanded = true }
                    .padding(horizontal = 8.dp, vertical = 6.dp)
            ) {
                Text(
                    question.options.firstOrNull { it.key == selected }?.let { "${it.key}. ${it.text}" } ?: "请选择",
                    fontSize = 13.sp,
                    color = if (selected.isBlank()) Tokens.TextTertiary else Tokens.TextPrimary
                )
                Text(" ▾", fontSize = 11.sp, color = Tokens.TextTertiary)
            }
            DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
                DropdownMenuItem(
                    text = { Text("请选择", fontSize = 13.sp) },
                    onClick = { expanded = false; onUpdate(question, null, "") }
                )
                question.options.forEach { option ->
                    DropdownMenuItem(
                        text = { Text("${option.key}. ${option.text}", fontSize = 13.sp) },
                        onClick = {
                            expanded = false
                            onUpdate(question, buildJsonArray { add(JsonPrimitive(option.key)) }.toString(), "")
                        }
                    )
                }
            }
        }
    }
}

private fun firstArrayValue(raw: String?): String {
    if (raw.isNullOrBlank()) return ""
    return runCatching {
        val element = AppJson.parseToJsonElement(raw)
        (element as? JsonArray)?.firstOrNull()?.let { (it as? JsonPrimitive)?.content }
            ?: (element as? JsonPrimitive)?.content
    }.getOrNull().orEmpty()
}

private fun arrayValues(raw: String?): List<String> {
    if (raw.isNullOrBlank()) return emptyList()
    return runCatching {
        AppJson.decodeFromString(ListSerializer(String.serializer()), raw)
    }.getOrDefault(emptyList())
}

@Composable
private fun SubQuestion(
    index: Int,
    question: Question,
    answer: LocalAnswer,
    onUpdate: (Question, String?, String) -> Unit
) {
    val type = question.type.ifBlank { question.typeCode.orEmpty() }
    Column(Modifier.fillMaxWidth().padding(top = 14.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(
                Modifier.size(22.dp).clip(RoundedCornerShape(11.dp)).background(Tokens.SkySoft),
                contentAlignment = Alignment.Center
            ) {
                Text("$index", fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = Tokens.Sky)
            }
            Spacer(Modifier.width(8.dp))
            Text(typeText(type), fontSize = 12.sp, color = Tokens.TextSecondary)
            Spacer(Modifier.weight(1f))
            Text("${trimScore(question.score)} 分", fontSize = 12.sp, color = Tokens.TextTertiary)
        }
        if (question.stem.isNotBlank()) {
            Spacer(Modifier.height(8.dp))
            RichContentView(question.stem, fontSizeSp = 15)
        }
        Spacer(Modifier.height(10.dp))
        when {
            isAdvanced(type) -> QuestionInteraction(
                question = question,
                answerJson = answer.answerJson,
                answerText = answer.answerText,
                onChange = { json, text -> onUpdate(question, json, text) }
            )
            isChoice(type) -> ChoiceOptions(question, answer, onUpdate)
            type == "FILL" -> FillInputs(question, answer, onUpdate)
            else -> EssayInput(question, answer, onUpdate)
        }
    }
}

@Composable
private fun ChoiceOptions(
    question: Question,
    answer: LocalAnswer,
    onUpdate: (Question, String?, String) -> Unit
) {
    val selected = arrayValues(answer.answerJson)
    question.options.forEach { option ->
        val active = selected.contains(option.key)
        Row(
            Modifier
                .fillMaxWidth()
                .padding(bottom = 8.dp)
                .clip(RoundedCornerShape(8.dp))
                .background(if (active) Tokens.PrimarySoft else Tokens.Surface)
                .border(1.dp, if (active) Tokens.Primary else Tokens.Border, RoundedCornerShape(8.dp))
                .clickable {
                    val next = selected.toMutableList()
                    if (question.type == "MULTIPLE") {
                        if (next.contains(option.key)) next.remove(option.key) else next.add(option.key)
                    } else {
                        next.clear(); next.add(option.key)
                    }
                    onUpdate(
                        question,
                        buildJsonArray { next.forEach { add(JsonPrimitive(it)) } }.toString(),
                        ""
                    )
                }
                .padding(10.dp),
            verticalAlignment = Alignment.Top
        ) {
            Box(
                Modifier.size(24.dp).clip(RoundedCornerShape(12.dp))
                    .background(if (active) Tokens.Primary else Tokens.SurfaceAlt),
                contentAlignment = Alignment.Center
            ) {
                Text(option.key, fontSize = 11.sp, color = if (active) Color.White else Tokens.TextSecondary)
            }
            Spacer(Modifier.width(8.dp))
            HtmlText(option.text.ifBlank { option.content.orEmpty() }, fontSizeSp = 14)
        }
    }
}

@Composable
private fun FillInputs(
    question: Question,
    answer: LocalAnswer,
    onUpdate: (Question, String?, String) -> Unit
) {
    val values = arrayValues(answer.answerJson).toMutableList()
    val blanks = question.blanks.coerceAtLeast(1)
    while (values.size < blanks) values.add("")
    List(blanks) { index ->
        OutlinedTextField(
            value = values.getOrElse(index) { "" },
            onValueChange = { value ->
                val next = values.toMutableList()
                while (next.size <= index) next.add("")
                next[index] = value
                onUpdate(
                    question,
                    buildJsonArray { next.forEach { add(JsonPrimitive(it)) } }.toString(),
                    ""
                )
            },
            label = { Text("第 ${index + 1} 空", fontSize = 12.sp) },
            singleLine = true,
            modifier = Modifier.fillMaxWidth().padding(bottom = 8.dp),
            shape = RoundedCornerShape(8.dp),
            colors = OutlinedTextFieldDefaults.colors(
                focusedBorderColor = Tokens.Primary,
                unfocusedBorderColor = Tokens.Border
            )
        )
    }
}

@Composable
private fun EssayInput(
    question: Question,
    answer: LocalAnswer,
    onUpdate: (Question, String?, String) -> Unit
) {
    OutlinedTextField(
        value = answer.answerText,
        onValueChange = { onUpdate(question, answer.answerJson, it) },
        placeholder = { Text("请输入作答内容", fontSize = 13.sp) },
        minLines = 4,
        modifier = Modifier.fillMaxWidth(),
        shape = RoundedCornerShape(8.dp),
        colors = OutlinedTextFieldDefaults.colors(
            focusedBorderColor = Tokens.Primary,
            unfocusedBorderColor = Tokens.Border
        )
    )
}

private fun trimScore(value: Double): String =
    if (value == value.toLong().toDouble()) value.toLong().toString() else "%.1f".format(value)

@Composable
private fun AudioMaterial(url: String) {
    var player by remember(url) { mutableStateOf<MediaPlayer?>(null) }
    var playing by remember(url) { mutableStateOf(false) }
    DisposableEffect(url) {
        onDispose {
            runCatching { player?.release() }
            player = null
        }
    }
    Row(
        Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically
    ) {
        SmallAction(if (playing) "暂停音频" else "播放音频") {
            if (playing) {
                runCatching { player?.pause() }
                playing = false
            } else {
                runCatching {
                    val mp = player ?: MediaPlayer().apply {
                        setDataSource(url)
                        prepare()
                        setOnCompletionListener { playing = false }
                    }
                    player = mp
                    mp.start()
                    playing = true
                }
            }
        }
        Spacer(Modifier.width(10.dp))
        Text("音频材料", fontSize = 13.sp, color = Tokens.TextSecondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}
