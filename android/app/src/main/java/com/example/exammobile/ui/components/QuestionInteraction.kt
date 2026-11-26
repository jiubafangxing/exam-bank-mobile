@file:OptIn(androidx.compose.foundation.layout.ExperimentalLayoutApi::class)

package com.example.exammobile.ui.components

import android.provider.OpenableColumns
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.example.exammobile.core.model.AppJson
import com.example.exammobile.core.model.Question
import com.example.exammobile.ui.theme.Tokens
import com.example.exammobile.ui.util.asObj
import com.example.exammobile.ui.util.arr
import com.example.exammobile.ui.util.contentOf
import com.example.exammobile.ui.util.double
import com.example.exammobile.ui.util.int
import com.example.exammobile.ui.util.interactionItems
import com.example.exammobile.ui.util.interactionOf
import com.example.exammobile.ui.util.str
import com.example.exammobile.ui.util.typeText
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.put
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.sin

private data class UiItem(val key: String, val content: String)

@Composable
fun QuestionInteraction(
    question: Question,
    answerJson: String?,
    answerText: String,
    onChange: (answerJson: String?, answerText: String) -> Unit,
    modifier: Modifier = Modifier
) {
    val key = question.paperQuestionId.ifBlank { question.questionId }
    val type = question.interactionType?.takeIf { it.isNotBlank() }
        ?: question.type.ifBlank { question.typeCode.orEmpty() }
    val interaction = interactionOf(question)
    val items = remember(key, question.interaction) { baseItems(question) }
    val leftItems = remember(key, question.interaction) { leftItemsOf(interaction, items) }
    val rightItems = remember(key, question.interaction) { rightItemsOf(interaction, items) }
    val gapItems = remember(key, question.interaction) {
        if (type == "INLINE_CHOICE") listOf(UiItem("RESPONSE", "请选择"))
        else objectsOf(interaction?.arr("gaps")).map { UiItem(it.str("key").orEmpty(), it.str("content").orEmpty()) }
            .filter { it.key.isNotBlank() }
    }
    val gapChoices = remember(key, question.interaction) {
        val raw = interaction?.arr("gapChoices") ?: interaction?.arr("inlineChoices")
            ?: interaction?.arr("choices")
        objectsOf(raw).map { UiItem(it.str("key").orEmpty(), it.str("content").orEmpty()) }
            .filter { it.key.isNotBlank() }
    }
    val hotspotItems = remember(key, question.interaction) {
        val raw = interaction?.arr("hotspots") ?: interaction?.arr("hottexts") ?: interaction?.arr("choices")
        objectsOf(raw).map { UiItem(it.str("key").orEmpty(), it.str("content").orEmpty()) }
            .filter { it.key.isNotBlank() }
            .ifEmpty { items }
    }

    Column(modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        when {
            type == "ORDER" -> OrderInteraction(items, answerJson, onChange)
            type == "MATCH" || type == "ASSOCIATE" ->
                MatchInteraction(question, leftItems, rightItems, answerJson, onChange)
            type == "GAP_MATCH" || type == "INLINE_CHOICE" ->
                GapInteraction(gapItems, gapChoices, answerJson, onChange)
            type in GRAPHIC_TYPES -> GraphicInteraction(
                question = question,
                type = type,
                interaction = interaction,
                hotspotItems = hotspotItems,
                gapChoices = gapChoices,
                answerJson = answerJson,
                onChange = onChange
            )
            type in listOf("HOT_TEXT", "HOT_SPOT") -> TokenInteraction(hotspotItems, answerJson, onChange)
            type == "SLIDER" -> SliderInteraction(interaction, answerJson, onChange)
            type == "UPLOAD" || type in listOf("DRAWING", "MEDIA", "CUSTOM", "PCI") ->
                ManualInteraction(question, type, answerText, onChange)
            else -> ManualInteraction(question, type, answerText, onChange)
        }
    }
}

private val GRAPHIC_TYPES = setOf(
    "HOT_SPOT", "GRAPHIC_ORDER", "GRAPHIC_ASSOCIATE", "GRAPHIC_GAP_MATCH", "SELECT_POINT", "POSITION_OBJECT"
)

private fun objectsOf(raw: JsonArray?): List<JsonObject> =
    raw.orEmpty().mapNotNull { it as? JsonObject }

private fun baseItems(question: Question): List<UiItem> {
    val interaction = interactionOf(question)
    val raw = interaction?.arr("choices") ?: interaction?.arr("items")
    val list = objectsOf(raw).map { UiItem(it.str("key").orEmpty(), it.str("content").orEmpty()) }
        .filter { it.key.isNotBlank() }
    if (list.isNotEmpty()) return list
    return question.options.map { UiItem(it.key, it.text.ifBlank { it.content.orEmpty() }) }
}

private fun leftItemsOf(interaction: JsonObject?, items: List<UiItem>): List<UiItem> {
    val sets = interaction?.arr("sets")
    if (sets != null && sets.size >= 2) {
        return objectsOf((sets[0] as? JsonObject)?.arr("choices"))
            .map { UiItem(it.str("key").orEmpty(), it.str("content").orEmpty()) }
            .filter { it.key.isNotBlank() }
    }
    return items.take((items.size + 1) / 2)
}

private fun rightItemsOf(interaction: JsonObject?, items: List<UiItem>): List<UiItem> {
    val sets = interaction?.arr("sets")
    if (sets != null && sets.size >= 2) {
        return objectsOf((sets[1] as? JsonObject)?.arr("choices"))
            .map { UiItem(it.str("key").orEmpty(), it.str("content").orEmpty()) }
            .filter { it.key.isNotBlank() }
    }
    return items.drop((items.size + 1) / 2)
}

private fun parseStringArray(raw: String?): List<String> {
    if (raw.isNullOrBlank()) return emptyList()
    return runCatching {
        (AppJson.parseToJsonElement(raw) as? JsonArray)?.mapNotNull {
            (it as? JsonPrimitive)?.contentOrNull
        }.orEmpty()
    }.getOrDefault(emptyList())
}

private fun parsePairs(raw: String?): List<List<String>> {
    if (raw.isNullOrBlank()) return emptyList()
    return runCatching {
        (AppJson.parseToJsonElement(raw) as? JsonArray).orEmpty().mapNotNull { row ->
            (row as? JsonArray)?.mapNotNull { (it as? JsonPrimitive)?.contentOrNull }
                ?.takeIf { it.size >= 2 }
        }
    }.getOrDefault(emptyList())
}

private fun parseMap(raw: String?): Map<String, String> {
    if (raw.isNullOrBlank()) return emptyMap()
    return runCatching {
        (AppJson.parseToJsonElement(raw) as? JsonObject).orEmpty().mapNotNull { (k, v) ->
            val value = (v as? JsonPrimitive)?.contentOrNull ?: return@mapNotNull null
            k to value
        }.toMap()
    }.getOrDefault(emptyMap())
}

private fun emitArray(values: List<String>): String =
    buildJsonArray { values.forEach { add(JsonPrimitive(it)) } }.toString()

private fun emitMap(values: Map<String, String>): String =
    buildJsonObject { values.forEach { (k, v) -> put(k, v) } }.toString()

@Composable
private fun Hint(text: String) {
    Text(text, fontSize = 13.sp, color = Tokens.TextSecondary)
}

@Composable
private fun ChoiceDropdown(
    value: String,
    options: List<UiItem>,
    placeholder: String = "请选择",
    onSelect: (String) -> Unit
) {
    var expanded by remember { mutableStateOf(false) }
    Box {
        Row(
            Modifier
                .clip(RoundedCornerShape(8.dp))
                .border(1.dp, Tokens.BorderStrong, RoundedCornerShape(8.dp))
                .background(Tokens.Surface)
                .clickable { expanded = true }
                .padding(horizontal = 10.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(
                options.firstOrNull { it.key == value }?.let { "${it.key}. ${it.content}".trim() }
                    ?: placeholder,
                fontSize = 13.sp,
                color = if (value.isBlank()) Tokens.TextTertiary else Tokens.TextPrimary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.widthIn(max = 190.dp)
            )
            Text(" ▾", fontSize = 12.sp, color = Tokens.TextTertiary)
        }
        DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
            DropdownMenuItem(
                text = { Text(placeholder, fontSize = 13.sp) },
                onClick = { expanded = false; onSelect("") }
            )
            options.forEach { option ->
                DropdownMenuItem(
                    text = { Text("${option.key}. ${option.content}", fontSize = 13.sp) },
                    onClick = { expanded = false; onSelect(option.key) }
                )
            }
        }
    }
}

@Composable
private fun OrderInteraction(items: List<UiItem>, answerJson: String?, onChange: (String?, String) -> Unit) {
    val key = items.joinToString(",") { it.key } + answerJson
    var order by remember(key) {
        mutableStateOf(parseStringArray(answerJson).ifEmpty { items.map { it.key } })
    }
    Hint("请按正确顺序排列：")
    order.forEachIndexed { index, itemKey ->
        val label = items.firstOrNull { it.key == itemKey }?.content.orEmpty().ifBlank { itemKey }
        Row(
            Modifier.fillMaxWidth()
                .clip(RoundedCornerShape(8.dp))
                .border(1.dp, Tokens.Border, RoundedCornerShape(8.dp))
                .background(Tokens.Surface)
                .padding(8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Box(
                Modifier.size(22.dp).clip(RoundedCornerShape(11.dp)).background(Tokens.Primary),
                contentAlignment = Alignment.Center
            ) { Text("${index + 1}", fontSize = 11.sp, color = Color.White) }
            Spacer(Modifier.width(8.dp))
            Text(label, fontSize = 14.sp, color = Tokens.TextPrimary, modifier = Modifier.weight(1f))
            SmallTextButton("上移", enabled = index > 0) {
                val list = order.toMutableList()
                val temp = list[index]; list[index] = list[index - 1]; list[index - 1] = temp
                order = list; onChange(emitArray(list), "")
            }
            SmallTextButton("下移", enabled = index < order.size - 1) {
                val list = order.toMutableList()
                val temp = list[index]; list[index] = list[index + 1]; list[index + 1] = temp
                order = list; onChange(emitArray(list), "")
            }
        }
    }
}

@Composable
private fun MatchInteraction(
    question: Question,
    leftItems: List<UiItem>,
    rightItems: List<UiItem>,
    answerJson: String?,
    onChange: (String?, String) -> Unit
) {
    val type = question.interactionType ?: question.type
    val initial = remember(answerJson) {
        val map = mutableStateMapOf<String, String>()
        parsePairs(answerJson).forEach { if (it.size >= 2) map[it[0]] = it[1] }
        map
    }
    Hint(if (type == "MATCH") "请将左侧与右侧正确匹配：" else "请选择相互关联的项：")
    leftItems.forEach { left ->
        Row(
            Modifier.fillMaxWidth()
                .clip(RoundedCornerShape(8.dp))
                .border(1.dp, Tokens.Border, RoundedCornerShape(8.dp))
                .padding(8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(left.content.ifBlank { left.key }, fontSize = 14.sp, color = Tokens.TextPrimary, modifier = Modifier.weight(1f))
            ChoiceDropdown(initial[left.key].orEmpty(), rightItems) { right ->
                if (right.isBlank()) initial.remove(left.key) else initial[left.key] = right
                val pairs = initial.entries.filter { it.value.isNotBlank() }
                val json = buildJsonArray {
                    pairs.forEach { add(buildJsonArray { add(JsonPrimitive(it.key)); add(JsonPrimitive(it.value)) }) }
                }.toString()
                onChange(json, "")
            }
        }
    }
}

@Composable
private fun GapInteraction(
    gapItems: List<UiItem>,
    gapChoices: List<UiItem>,
    answerJson: String?,
    onChange: (String?, String) -> Unit
) {
    val values = remember(answerJson) {
        val map = mutableStateMapOf<String, String>()
        map.putAll(parseMap(answerJson))
        map
    }
    Hint("请为每个空选择答案：")
    gapItems.forEach { gap ->
        Row(
            Modifier.fillMaxWidth()
                .clip(RoundedCornerShape(8.dp))
                .border(1.dp, Tokens.Border, RoundedCornerShape(8.dp))
                .padding(8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(gap.content.ifBlank { gap.key }, fontSize = 14.sp, color = Tokens.TextPrimary, modifier = Modifier.weight(1f))
            ChoiceDropdown(values[gap.key].orEmpty(), gapChoices) { choice ->
                if (choice.isBlank()) values.remove(gap.key) else values[gap.key] = choice
                onChange(emitMap(values), "")
            }
        }
    }
}

@Composable
private fun TokenInteraction(items: List<UiItem>, answerJson: String?, onChange: (String?, String) -> Unit) {
    var selected by remember(answerJson) { mutableStateOf(parseStringArray(answerJson)) }
    Hint("请选择正确区域/选项：")
    FlowTokens(items, selected) { itemKey ->
        selected = if (selected.contains(itemKey)) selected - itemKey else selected + itemKey
        onChange(emitArray(selected), "")
    }
}

@Composable
private fun FlowTokens(items: List<UiItem>, selected: List<String>, onToggle: (String) -> Unit) {
    FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        items.forEach { item ->
            val active = selected.contains(item.key)
            Row(
                Modifier
                    .clip(RoundedCornerShape(16.dp))
                    .background(if (active) Tokens.PrimarySoft else Tokens.Surface)
                    .border(1.dp, if (active) Tokens.Primary else Tokens.BorderStrong, RoundedCornerShape(16.dp))
                    .clickable { onToggle(item.key) }
                    .padding(horizontal = 12.dp, vertical = 6.dp)
            ) {
                Text(
                    if (item.content.isBlank()) item.key else "${item.key} · ${item.content}",
                    fontSize = 13.sp,
                    color = if (active) Tokens.Primary else Tokens.TextPrimary
                )
            }
        }
    }
}

@Composable
private fun SmallTextButton(text: String, enabled: Boolean = true, onClick: () -> Unit) {
    Box(
        Modifier
            .clip(RoundedCornerShape(6.dp))
            .border(1.dp, Tokens.BorderStrong, RoundedCornerShape(6.dp))
            .clickable(enabled = enabled, onClick = onClick)
            .padding(horizontal = 7.dp, vertical = 4.dp)
    ) {
        Text(text, fontSize = 12.sp, color = if (enabled) Tokens.TextPrimary else Tokens.TextTertiary)
    }
}

private fun coordsOf(hotspot: JsonObject): List<Double> {
    val raw = hotspot["coords"]
    if (raw is JsonArray) {
        return raw.mapNotNull { (it as? JsonPrimitive)?.contentOrNull?.toDoubleOrNull() }
    }
    return (raw as? JsonPrimitive)?.contentOrNull
        ?.split(Regex("[ ,]+"))
        ?.mapNotNull { it.toDoubleOrNull() }
        .orEmpty()
}

private fun shapeOf(hotspot: JsonObject): String =
    (hotspot.str("shape") ?: "rect").lowercase().let { if (it == "default") "rect" else it }

private fun containsPoint(hotspot: JsonObject, x: Double, y: Double): Boolean {
    val nums = coordsOf(hotspot)
    if (nums.size < 2) return false
    return when (shapeOf(hotspot)) {
        "circle" -> {
            val r = nums.getOrElse(2) { 1.0 }
            val dx = x - nums[0]; val dy = y - nums[1]
            dx * dx + dy * dy <= r * r
        }
        "ellipse" -> {
            val rx = nums.getOrElse(2) { 1.0 }.coerceAtLeast(0.01)
            val ry = nums.getOrElse(3) { 1.0 }.coerceAtLeast(0.01)
            val dx = (x - nums[0]) / rx; val dy = (y - nums[1]) / ry
            dx * dx + dy * dy <= 1.0
        }
        "poly" -> {
            var inside = false
            var j = nums.size - 2
            var i = 0
            while (i + 1 < nums.size) {
                val xi = nums[i]; val yi = nums[i + 1]
                val xj = nums[j]; val yj = nums[j + 1]
                if ((yi > y) != (yj > y) && x < (xj - xi) * (y - yi) / ((yj - yi).takeIf { it != 0.0 } ?: 0.00001) + xi) {
                    inside = !inside
                }
                j = i; i += 2
            }
            inside
        }
        else -> {
            val left = minOf(nums.getOrElse(0) { 0.0 }, nums.getOrElse(2) { 0.0 })
            val right = maxOf(nums.getOrElse(0) { 0.0 }, nums.getOrElse(2) { 0.0 })
            val top = minOf(nums.getOrElse(1) { 0.0 }, nums.getOrElse(3) { 0.0 })
            val bottom = maxOf(nums.getOrElse(1) { 0.0 }, nums.getOrElse(3) { 0.0 })
            x in left..right && y in top..bottom
        }
    }
}

@Composable
private fun GraphicInteraction(
    question: Question,
    type: String,
    interaction: JsonObject?,
    hotspotItems: List<UiItem>,
    gapChoices: List<UiItem>,
    answerJson: String?,
    onChange: (String?, String) -> Unit
) {
    val imageUrl = interaction.str("imageUrl").orEmpty()
    val hotspots = remember(interaction) {
        objectsOf(interaction?.arr("hotspots")).filter { !it.str("key").isNullOrBlank() }
    }
    val pointType = type == "SELECT_POINT" || type == "POSITION_OBJECT"
    var stageError by remember(imageUrl) { mutableStateOf(false) }
    var stageW by remember(imageUrl) { mutableIntStateOf(0) }
    var stageH by remember(imageUrl) { mutableIntStateOf(0) }
    var selected by remember(answerJson) { mutableStateOf(parseStringArray(answerJson)) }
    val pairs = remember(answerJson) {
        parsePairs(answerJson).map { it.toList() }.toMutableStateList()
    }
    var assocPending by remember(answerJson) { mutableStateOf("") }
    val graphicGaps = remember(answerJson) {
        val map = mutableStateMapOf<String, String>()
        map.putAll(parseMap(answerJson))
        map
    }
    var gapToken by remember { mutableStateOf("") }
    val point = remember(answerJson) {
        val map = parseMap(answerJson)
        val px = map["x"]?.toDoubleOrNull()
        val py = map["y"]?.toDoubleOrNull()
        mutableStateOf(px to py)
    }
    var manualX by remember(answerJson) { mutableStateOf(point.value.first?.toString().orEmpty()) }
    var manualY by remember(answerJson) { mutableStateOf(point.value.second?.toString().orEmpty()) }

    val hasStage = imageUrl.isNotBlank() && !stageError &&
        (pointType || hotspots.isNotEmpty())

    val hint = when (type) {
        "GRAPHIC_ORDER" -> "请按正确顺序依次点击图片区域："
        "GRAPHIC_ASSOCIATE" -> "请依次点击两个区域建立关联："
        "GRAPHIC_GAP_MATCH" -> "请将下方选项匹配到图片区域："
        "SELECT_POINT", "POSITION_OBJECT" -> "请在图片上点击正确位置："
        else -> "请点击图片中的正确区域："
    }
    Hint(hint)

    if (hasStage) {
        Box(
            Modifier
                .fillMaxWidth()
                .aspectRatio(if (stageW > 0 && stageH > 0) stageW.toFloat() / stageH.toFloat() else 16f / 9f)
                .clip(RoundedCornerShape(8.dp))
                .background(Tokens.SurfaceAlt)
        ) {
            AsyncImage(
                model = imageUrl,
                contentDescription = "题目图片",
                modifier = Modifier.fillMaxSize(),
                contentScale = ContentScale.FillBounds,
                onSuccess = {
                    stageW = it.painter.intrinsicSize.width.toInt()
                    stageH = it.painter.intrinsicSize.height.toInt()
                },
                onError = { stageError = true }
            )
            Canvas(
                Modifier
                    .fillMaxSize()
                    .pointerInput(type, hotspots, stageW, stageH, gapToken, assocPending, selected, pairs.size) {
                        detectTapGestures { offset ->
                            val w = stageW.toFloat()
                            val h = stageH.toFloat()
                            if (w <= 0f || h <= 0f) return@detectTapGestures
                            val x = offset.x / size.width * w
                            val y = offset.y / size.height * h
                            if (pointType) {
                                point.value = x.toDouble() to y.toDouble()
                                manualX = x.toString(); manualY = y.toString()
                                onChange(buildJsonObject { put("x", x.toDouble()); put("y", y.toDouble()) }.toString(), "")
                                return@detectTapGestures
                            }
                            val hit = hotspots.firstOrNull { containsPoint(it, x.toDouble(), y.toDouble()) }
                                ?: return@detectTapGestures
                            val hitKey = hit.str("key").orEmpty()
                            when (type) {
                                "GRAPHIC_ASSOCIATE" -> {
                                    if (assocPending.isBlank()) {
                                        assocPending = hitKey
                                    } else if (assocPending == hitKey) {
                                        assocPending = ""
                                    } else {
                                        val pair = listOf(assocPending, hitKey)
                                        val exists = pairs.any {
                                            (it[0] == pair[0] && it[1] == pair[1]) ||
                                                (it[0] == pair[1] && it[1] == pair[0])
                                        }
                                        if (!exists) pairs.add(pair)
                                        assocPending = ""
                                        onChange(buildJsonArray {
                                            pairs.forEach { p -> add(buildJsonArray { p.forEach { add(JsonPrimitive(it)) } }) }
                                        }.toString(), "")
                                    }
                                }
                                "GRAPHIC_GAP_MATCH" -> {
                                    if (gapToken.isNotBlank()) {
                                        graphicGaps[hitKey] = gapToken
                                        gapToken = ""
                                        onChange(emitMap(graphicGaps), "")
                                    }
                                }
                                else -> {
                                    selected = if (selected.contains(hitKey)) selected - hitKey else selected + hitKey
                                    onChange(emitArray(selected), "")
                                }
                            }
                        }
                    }
            ) {
                val w = stageW.toFloat()
                val h = stageH.toFloat()
                if (w <= 0f || h <= 0f) return@Canvas
                val sx = size.width / w
                val sy = size.height / h
                fun active(hotspot: JsonObject): Boolean {
                    val k = hotspot.str("key").orEmpty()
                    return when (type) {
                        "GRAPHIC_ASSOCIATE" -> assocPending == k || pairs.any { it.contains(k) }
                        "GRAPHIC_GAP_MATCH" -> graphicGaps.containsKey(k)
                        else -> selected.contains(k)
                    }
                }
                hotspots.forEach { hotspot ->
                    val isActive = active(hotspot)
                    val fill = if (isActive) Tokens.Primary.copy(alpha = 0.35f) else Tokens.Primary.copy(alpha = 0.08f)
                    val stroke = if (isActive) Tokens.PrimaryDark else Tokens.Primary
                    val nums = coordsOf(hotspot)
                    when (shapeOf(hotspot)) {
                        "circle" -> {
                            val r = nums.getOrElse(2) { 1.0 }.toFloat()
                            drawCircle(fill, r * sx, Offset(nums[0].toFloat() * sx, nums[1].toFloat() * sy))
                            drawCircle(stroke, r * sx, Offset(nums[0].toFloat() * sx, nums[1].toFloat() * sy), style = Stroke(2f))
                        }
                        "ellipse" -> {
                            val rx = nums.getOrElse(2) { 1.0 }.toFloat()
                            val ry = nums.getOrElse(3) { 1.0 }.toFloat()
                            val topLeft = Offset((nums[0].toFloat() - rx) * sx, (nums[1].toFloat() - ry) * sy)
                            val sz = Size(rx * 2 * sx, ry * 2 * sy)
                            drawOval(fill, topLeft, sz)
                            drawOval(stroke, topLeft, sz, style = Stroke(2f))
                        }
                        "poly" -> {
                            val path = Path()
                            var i = 0
                            while (i + 1 < nums.size) {
                                val px = nums[i].toFloat() * sx
                                val py = nums[i + 1].toFloat() * sy
                                if (i == 0) path.moveTo(px, py) else path.lineTo(px, py)
                                i += 2
                            }
                            path.close()
                            drawPath(path, fill)
                            drawPath(path, stroke, style = Stroke(2f))
                        }
                        else -> {
                            val left = nums.getOrElse(0) { 0.0 }.toFloat()
                            val top = nums.getOrElse(1) { 0.0 }.toFloat()
                            val right = nums.getOrElse(2) { 0.0 }.toFloat()
                            val bottom = nums.getOrElse(3) { 0.0 }.toFloat()
                            val topLeft = Offset(minOf(left, right) * sx, minOf(top, bottom) * sy)
                            val sz = Size(abs(right - left).coerceAtLeast(1f) * sx, abs(bottom - top).coerceAtLeast(1f) * sy)
                            drawRect(fill, topLeft, sz)
                            drawRect(stroke, topLeft, sz, style = Stroke(2f))
                        }
                    }
                }
                val marker = point.value
                if (pointType && marker.first != null && marker.second != null) {
                    val center = Offset(marker.first!!.toFloat() * sx, marker.second!!.toFloat() * sy)
                    drawCircle(Color(0xCCDC2626), radius = maxOf(size.width / 80f, 8f), center = center)
                    drawCircle(Color.White, radius = maxOf(size.width / 80f, 8f), center = center, style = Stroke(2f))
                }
            }
        }
    }

    if (stageError) {
        Hint("图片加载失败，请使用下方备选作答方式。")
    }

    when (type) {
        "GRAPHIC_GAP_MATCH" -> {
            if (!stageError) {
                FlowTokens(gapChoices, listOf(gapToken)) { key ->
                    gapToken = if (gapToken == key) "" else key
                }
                Hint("先选择下方选项，再点击图片区域完成匹配。")
            }
            if (stageError) {
                TokenInteraction(hotspotItems, answerJson, onChange)
            }
        }
        "GRAPHIC_ASSOCIATE" -> {
            if (!stageError) {
                FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    pairs.forEachIndexed { index, pair ->
                        Row(
                            Modifier
                                .clip(RoundedCornerShape(14.dp))
                                .border(1.dp, Tokens.Border, RoundedCornerShape(14.dp))
                                .padding(horizontal = 10.dp, vertical = 4.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text(
                                "${contentOf(question, pair[0]).ifBlank { pair[0] }} ↔ ${
                                    contentOf(question, pair[1]).ifBlank { pair[1] }
                                }",
                                fontSize = 13.sp
                            )
                            Spacer(Modifier.width(6.dp))
                            SmallTextButton("移除") {
                                pairs.removeAt(index)
                                onChange(buildJsonArray {
                                    pairs.forEach { p -> add(buildJsonArray { p.forEach { add(JsonPrimitive(it)) } }) }
                                }.toString(), "")
                            }
                        }
                    }
                    if (pairs.isEmpty()) Hint("依次点击两个区域建立关联。")
                }
            } else {
                TokenInteraction(hotspotItems, answerJson, onChange)
            }
        }
        "GRAPHIC_ORDER", "HOT_SPOT" -> {
            if (stageError || hotspots.isEmpty()) TokenInteraction(hotspotItems, answerJson, onChange)
        }
        "SELECT_POINT", "POSITION_OBJECT" -> {
        }
    }

    if (pointType) {
        Hint("已选坐标：X ${point.value.first?.let { trimNumber(it) } ?: "-"} / Y ${point.value.second?.let { trimNumber(it) } ?: "-"}")
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
            OutlinedTextField(
                value = manualX,
                onValueChange = { manualX = it },
                label = { Text("X", fontSize = 12.sp) },
                singleLine = true,
                modifier = Modifier.weight(1f)
            )
            OutlinedTextField(
                value = manualY,
                onValueChange = { manualY = it },
                label = { Text("Y", fontSize = 12.sp) },
                singleLine = true,
                modifier = Modifier.weight(1f)
            )
            SmallTextButton("确认位置") {
                val x = manualX.toDoubleOrNull() ?: 0.0
                val y = manualY.toDoubleOrNull() ?: 0.0
                point.value = x to y
                onChange(buildJsonObject { put("x", x); put("y", y) }.toString(), "")
            }
        }
    }
}

private fun trimNumber(value: Double): String =
    if (value == value.toLong().toDouble()) value.toLong().toString() else "%.2f".format(value)

@Composable
private fun SliderInteraction(interaction: JsonObject?, answerJson: String?, onChange: (String?, String) -> Unit) {
    val min = interaction.double("min") ?: 0.0
    val max = interaction.double("max") ?: 100.0
    val step = interaction.double("step") ?: 1.0
    val initial = remember(answerJson) {
        runCatching {
            val element = answerJson?.let { AppJson.parseToJsonElement(it) }
            when (element) {
                is JsonPrimitive -> element.contentOrNull?.toDoubleOrNull()
                is JsonObject -> element.double("value")
                else -> null
            }
        }.getOrNull() ?: min
    }
    var value by remember(answerJson) { mutableFloatStateOf(initial.toFloat()) }
    Hint("请拖动滑块选择答案：${trimNumber(value.toDouble())}")
    Slider(
        value = value,
        onValueChange = { value = it },
        valueRange = if (max > min) min.toFloat()..max.toFloat() else 0f..100f,
        steps = if (step > 0 && max > min) (((max - min) / step).toInt() - 1).coerceAtLeast(0) else 0,
        onValueChangeFinished = { onChange(trimNumber(value.toDouble()), "") }
    )
}

@Composable
private fun ManualInteraction(
    question: Question,
    type: String,
    answerText: String,
    onChange: (String?, String) -> Unit
) {
    val context = LocalContext.current
    var text by remember(question.paperQuestionId) { mutableStateOf(answerText) }
    val hint = when (type) {
        "UPLOAD" -> "请上传作答文件；具体文件由监考端接收并人工评阅。"
        "DRAWING" -> "请在纸上绘图后拍照上传，或联系监考端。"
        "MEDIA" -> "请上传音频/视频作答文件。"
        "PCI" -> "该题为可移植自定义交互，请在支持的客户端中作答。"
        "CUSTOM" -> "该题型需要人工评阅，请填写作答说明。"
        else -> "请输入作答内容"
    }
    Hint(hint)
    if (type == "UPLOAD" || type == "MEDIA") {
        val launcher = rememberLauncherForActivityResult(ActivityResultContracts.GetContent()) { uri ->
            if (uri != null) {
                val name = runCatching {
                    context.contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                        if (cursor.moveToFirst()) {
                            val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                            if (index >= 0) cursor.getString(index) else null
                        } else null
                    }
                }.getOrNull() ?: uri.lastPathSegment ?: "作答文件"
                text = name
                onChange(null, name)
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
            SmallTextButton("选择文件") { launcher.launch(if (type == "MEDIA") "*/*" else "*/*") }
            Text(text.ifBlank { "未选择文件" }, fontSize = 13.sp, color = Tokens.TextSecondary)
        }
    } else {
        OutlinedTextField(
            value = text,
            onValueChange = { text = it; onChange(null, it) },
            placeholder = { Text("请输入作答内容或说明", fontSize = 13.sp) },
            minLines = 5,
            modifier = Modifier.fillMaxWidth(),
            shape = RoundedCornerShape(8.dp),
            colors = OutlinedTextFieldDefaults.colors(
                focusedBorderColor = Tokens.Primary,
                unfocusedBorderColor = Tokens.BorderStrong
            )
        )
    }
}
