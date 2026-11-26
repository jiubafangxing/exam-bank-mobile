package com.example.exammobile.ui.components

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.exammobile.core.model.AppJson
import com.example.exammobile.core.network.ApiException
import com.example.exammobile.data.CandidateRepository
import com.example.exammobile.ui.theme.Tokens
import com.example.exammobile.ui.util.toast
import kotlinx.coroutines.launch
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put

@Composable
fun AppealDialog(
    visible: Boolean,
    repository: CandidateRepository,
    onDismiss: () -> Unit,
    onSubmitted: () -> Unit,
    examId: String? = null,
    attemptId: String? = null,
    paperQuestionId: String? = null,
    questionId: String? = null,
    titleText: String = "成绩申诉",
    questionLabel: String? = null
) {
    if (!visible) return
    val context = androidx.compose.ui.platform.LocalContext.current
    val scope = rememberCoroutineScope()
    var reason by remember(visible) { mutableStateOf("") }
    var expectedScore by remember(visible) { mutableStateOf("") }
    var submitting by remember { mutableStateOf(false) }

    AlertDialog(
        onDismissRequest = { if (!submitting) onDismiss() },
        title = { Text(titleText, fontSize = 17.sp, fontWeight = FontWeight.SemiBold) },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState())) {
                Text(
                    if (questionLabel != null) "申诉题目：$questionLabel。提交后由考务老师复核。"
                    else "提交后由考务老师复核，处理结果会通过站内消息通知你。",
                    fontSize = 12.sp,
                    color = Tokens.TextSecondary,
                    lineHeight = 18.sp
                )
                Spacer(Modifier.height(12.dp))
                OutlinedTextField(
                    value = reason,
                    onValueChange = { if (it.length <= 500) reason = it },
                    label = { Text("申诉理由", fontSize = 13.sp) },
                    placeholder = { Text("请说明你认为评分有误的具体原因", fontSize = 12.sp) },
                    minLines = 4,
                    supportingText = { Text("${reason.length}/500", fontSize = 11.sp) },
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(10.dp),
                    colors = OutlinedTextFieldDefaults.colors(
                        focusedBorderColor = Tokens.Primary,
                        unfocusedBorderColor = Tokens.Border
                    )
                )
                Spacer(Modifier.height(10.dp))
                OutlinedTextField(
                    value = expectedScore,
                    onValueChange = { expectedScore = it },
                    label = { Text("期望分数", fontSize = 13.sp) },
                    placeholder = { Text("可不填", fontSize = 12.sp) },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(10.dp),
                    colors = OutlinedTextFieldDefaults.colors(
                        focusedBorderColor = Tokens.Primary,
                        unfocusedBorderColor = Tokens.Border
                    )
                )
            }
        },
        confirmButton = {
            TextButton(
                enabled = !submitting,
                onClick = {
                    if (reason.isBlank()) {
                        context.toast("请填写申诉理由")
                        return@TextButton
                    }
                    scope.launch {
                        submitting = true
                        try {
                            val body = buildJsonObject {
                                put("reason", reason.trim())
                                if (expectedScore.isNotBlank()) put("expectedScore", expectedScore.trim())
                                attemptId?.takeIf { it.isNotBlank() }?.let { put("attemptId", it) }
                                paperQuestionId?.takeIf { it.isNotBlank() }?.let { put("paperQuestionId", it) }
                                examId?.takeIf { it.isNotBlank() }?.let { put("examId", it) }
                                questionId?.takeIf { it.isNotBlank() }?.let { put("questionId", it) }
                            }
                            repository.createAppeal(body)
                            context.toast("申诉已提交")
                            onDismiss()
                            onSubmitted()
                        } catch (e: Exception) {
                            context.toast((e as? ApiException)?.message ?: "提交失败")
                        } finally {
                            submitting = false
                        }
                    }
                }
            ) { Text(if (submitting) "提交中…" else "提交申诉", color = Tokens.Primary) }
        },
        dismissButton = {
            TextButton(onClick = onDismiss, enabled = !submitting) {
                Text("取消", color = Tokens.TextSecondary)
            }
        },
        containerColor = Tokens.Surface
    )
}
