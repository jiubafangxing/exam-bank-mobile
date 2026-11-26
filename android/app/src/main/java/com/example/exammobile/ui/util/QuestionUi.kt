package com.example.exammobile.ui.util

import com.example.exammobile.core.model.InteractionItemModel
import com.example.exammobile.core.model.Question
import com.example.exammobile.core.model.WrongQuestion
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.doubleOrNull
import kotlinx.serialization.json.intOrNull

val QUESTION_TYPE_TEXT = mapOf(
    "SINGLE" to "单选题", "MULTIPLE" to "多选题", "JUDGE" to "判断题", "FILL" to "填空题",
    "ESSAY" to "问答题", "TRANSLATION" to "翻译题", "ORDER" to "排序题", "MATCH" to "匹配题",
    "ASSOCIATE" to "关联题", "GAP_MATCH" to "拖拽填空题", "INLINE_CHOICE" to "文内选择题",
    "HOT_TEXT" to "文中选词", "HOT_SPOT" to "图片热区题", "GRAPHIC_ORDER" to "图片排序题",
    "GRAPHIC_ASSOCIATE" to "图片关联题", "GRAPHIC_GAP_MATCH" to "图片拖拽填空题",
    "SELECT_POINT" to "图片选点题", "POSITION_OBJECT" to "对象定位题", "SLIDER" to "滑块数值题",
    "UPLOAD" to "文件上传题", "DRAWING" to "绘图题", "MEDIA" to "音视频题",
    "CUSTOM" to "自定义交互题", "PCI" to "可移植自定义题", "COMPOSITE" to "复合题"
)

val GROUP_KIND_TEXT = mapOf(
    "CLOZE" to "完形填空", "READING" to "阅读理解", "SEVEN_OUT_OF_FIVE" to "七选五",
    "WORD_BANK" to "选词填空", "GRAMMAR_FILL" to "语法填空", "PROOFREAD" to "短文改错",
    "INFO_MATCH" to "信息匹配", "LISTENING" to "听力套题", "CHART" to "图表/数据题",
    "MATERIAL_ANALYSIS" to "材料分析", "CASE_ANALYSIS" to "案例分析",
    "EXPERIMENT" to "实验探究", "CALCULATION" to "计算/综合计算", "TASK_READING" to "任务型阅读",
    "PROJECT" to "项目式/情境综合", "MULTI_BLANK" to "多空填空", "MATCH_GROUP" to "连线/匹配题组",
    "CUSTOM_GROUP" to "自定义题组"
)

fun typeText(code: String?): String =
    code?.let { QUESTION_TYPE_TEXT[it] } ?: code ?: "题目"

fun kindText(kind: String?): String = kind?.let { GROUP_KIND_TEXT[it] } ?: kind.orEmpty()

fun isChoice(code: String?): Boolean =
    code in listOf("SINGLE", "MULTIPLE", "JUDGE")

fun isEssay(code: String?): Boolean =
    code in listOf("ESSAY", "TRANSLATION")

fun isAdvanced(code: String?): Boolean =
    !code.isNullOrBlank() && code !in listOf("SINGLE", "MULTIPLE", "JUDGE", "FILL", "ESSAY", "TRANSLATION")

fun questionType(question: Question): String = question.type.ifBlank { question.typeCode.orEmpty() }

fun JsonElement?.asObj(): JsonObject? = this as? JsonObject

fun JsonObject?.str(key: String): String? =
    (this?.get(key) as? JsonPrimitive)?.contentOrNull

fun JsonObject?.int(key: String): Int? =
    (this?.get(key) as? JsonPrimitive)?.intOrNull

fun JsonObject?.double(key: String): Double? =
    (this?.get(key) as? JsonPrimitive)?.doubleOrNull

fun JsonObject?.arr(key: String): JsonArray? = this?.get(key) as? JsonArray
fun JsonObject?.obj(key: String): JsonObject? = this?.get(key) as? JsonObject

private fun toItems(list: JsonArray?): List<InteractionItemModel> =
    list.orEmpty().mapNotNull { element ->
        val obj = element as? JsonObject ?: return@mapNotNull null
        val key = obj.str("key") ?: return@mapNotNull null
        if (key.isBlank()) null else InteractionItemModel(key, obj.str("content").orEmpty())
    }

fun interactionOf(question: Question): JsonObject? = question.interaction.asObj()

fun interactionItems(question: Question): List<InteractionItemModel> {
    val interaction = interactionOf(question) ?: return emptyList()
    val sets = interaction.arr("sets")
    if (sets != null) {
        val first = (sets.getOrNull(0) as? JsonObject)?.arr("choices")
        val second = (sets.getOrNull(1) as? JsonObject)?.arr("choices")
        return toItems(first) + toItems(second)
    }
    return toItems(interaction.arr("items")) +
        toItems(interaction.arr("choices")) +
        toItems(interaction.arr("gaps")) +
        toItems(interaction.arr("gapChoices")) +
        toItems(interaction.arr("inlineChoices")) +
        toItems(interaction.arr("hotspots")) +
        toItems(interaction.arr("hottexts"))
}

fun contentOf(question: Question, key: String): String =
    interactionItems(question).firstOrNull { it.key == key }?.content.orEmpty()

fun formatInteractionAnswer(question: Question, raw: String?): String {
    if (raw.isNullOrBlank()) return ""
    val parsed = runCatching { com.example.exammobile.core.model.AppJson.parseToJsonElement(raw) }.getOrNull()
        ?: return raw
    val label: (Any?) -> String = { value ->
        val key = value?.toString() ?: ""
        contentOf(question, key).ifBlank { key }
    }
    return when (parsed) {
        is JsonArray -> parsed.joinToString("；") { item ->
            when (item) {
                is JsonArray -> item.joinToString(" → ") { label((it as? JsonPrimitive)?.contentOrNull ?: it.toString()) }
                is JsonObject -> {
                    val left = item["left"] ?: item["source"] ?: item["from"] ?: item["l"]
                    val right = item["right"] ?: item["target"] ?: item["to"] ?: item["r"]
                    listOfNotNull(left, right).joinToString(" → ") { label((it as? JsonPrimitive)?.contentOrNull ?: it.toString()) }
                }
                else -> label((item as? JsonPrimitive)?.contentOrNull ?: item.toString())
            }
        }
        is JsonObject -> parsed.entries.joinToString("；") { (key, value) ->
            val valueKey = (value as? JsonPrimitive)?.contentOrNull ?: value.toString()
            "${contentOf(question, key).ifBlank { key }} → ${label(valueKey)}"
        }
        else -> label((parsed as? JsonPrimitive)?.contentOrNull ?: parsed.toString())
    }
}

fun wrongTypeCode(wrong: WrongQuestion): String =
    wrong.interactionType ?: wrong.typeCode ?: wrong.questionType.orEmpty()

fun wrongDisplayAnswer(wrong: WrongQuestion): String {
    val marker = wrong.expectedText
    if (!marker.isNullOrBlank()) {
        val formatted = formatInteractionAnswer(
            Question(
                paperQuestionId = wrong.questionId,
                interactionType = wrong.interactionType,
                interaction = wrong.interaction
            ),
            marker
        )
        if (formatted.isNotBlank()) return formatted
    }
    return wrong.displayAnswer
        ?: wrong.answerText
        ?: wrong.expectedText
        ?: "-"
}
