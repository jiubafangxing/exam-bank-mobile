package com.example.exammobile.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AccountCircle
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Phone
import androidx.compose.material.icons.filled.Send
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.exammobile.ui.components.IconTile
import com.example.exammobile.ui.components.PagePadding
import com.example.exammobile.ui.components.PageScaffold
import com.example.exammobile.ui.components.PrimaryButton
import com.example.exammobile.ui.components.SecondaryButton
import com.example.exammobile.ui.components.SectionCard
import com.example.exammobile.ui.navigation.AppNav
import com.example.exammobile.ui.theme.Tokens
import com.example.exammobile.ui.util.toast
import com.example.exammobile.ui.viewmodel.AuthViewModel
import kotlinx.coroutines.delay

private val PHONE_REGEX = Regex("^1\\d{10}$")

@Composable
private fun AuthField(
    label: String,
    value: String,
    onChange: (String) -> Unit,
    password: Boolean = false,
    keyboardType: KeyboardType = KeyboardType.Text,
    icon: ImageVector? = null
) {
    OutlinedTextField(
        value = value,
        onValueChange = onChange,
        label = { Text(label, fontSize = 13.sp) },
        singleLine = true,
        leadingIcon = icon?.let {
            { Icon(it, contentDescription = null, tint = Tokens.TextTertiary) }
        },
        modifier = Modifier.fillMaxWidth(),
        shape = RoundedCornerShape(14.dp),
        visualTransformation = if (password) PasswordVisualTransformation() else VisualTransformation.None,
        keyboardOptions = KeyboardOptions(keyboardType = if (password) KeyboardType.Password else keyboardType),
        colors = OutlinedTextFieldDefaults.colors(
            focusedBorderColor = Tokens.Primary,
            unfocusedBorderColor = Tokens.Border,
            focusedLabelColor = Tokens.Primary,
            focusedContainerColor = Tokens.Surface,
            unfocusedContainerColor = Tokens.Surface
        )
    )
}

@Composable
private fun SendCodeButton(phone: String, countdown: Int, onClick: () -> Unit) {
    SecondaryButton(
        if (countdown > 0) "${countdown}s" else "发送验证码",
        onClick = onClick,
        enabled = countdown <= 0 && PHONE_REGEX.matches(phone.trim())
    )
}

@Composable
private fun CountdownEffect(countdown: Int, onChange: (Int) -> Unit) {
    LaunchedEffect(countdown) {
        if (countdown > 0) {
            delay(1000)
            onChange(countdown - 1)
        }
    }
}

@Composable
fun LoginScreen(authVm: AuthViewModel, nav: AppNav) {
    var username by remember { mutableStateOf("") }
    var password by remember { mutableStateOf("") }
    val submitting by authVm.submitting.collectAsState()
    val meta by authVm.meta.collectAsState()
    val deviceAlert by authVm.deviceAlert.collectAsState()

    PageScaffold { padding ->
        Column(
            Modifier
                .padding(padding)
                .fillMaxSize()
                .background(Tokens.Background)
                .verticalScroll(rememberScrollState())
        ) {
            Column(
                Modifier
                    .fillMaxWidth()
                    .background(
                        Brush.verticalGradient(
                            listOf(Tokens.PrimarySoft, Tokens.Cream, Tokens.Background)
                        )
                    )
                    .padding(start = 24.dp, end = 24.dp, top = 56.dp, bottom = 28.dp)
            ) {
                Box(
                    Modifier.size(52.dp).clip(RoundedCornerShape(16.dp))
                        .background(Tokens.Surface)
                        .border(1.dp, Tokens.PrimaryLine, RoundedCornerShape(16.dp)),
                    contentAlignment = Alignment.Center
                ) {
                    Text("考", fontSize = 24.sp, fontWeight = FontWeight.Bold, color = Tokens.PrimaryDark)
                }
                Spacer(Modifier.height(16.dp))
                Text("在线考试", fontSize = 28.sp, fontWeight = FontWeight.Bold, color = Tokens.TextPrimary)
                Spacer(Modifier.height(6.dp))
                Text("考生端 · 随时查看考试与练习", fontSize = 14.sp, color = Tokens.TextSecondary)
            }

            SectionCard(Modifier.padding(horizontal = 20.dp)) {
                Text("账号登录", fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Tokens.TextPrimary)
                Spacer(Modifier.height(14.dp))
                AuthField("用户名", username, { username = it }, icon = Icons.Filled.AccountCircle)
                Spacer(Modifier.height(12.dp))
                AuthField("密码", password, { password = it }, password = true, icon = Icons.Filled.Lock)
                Spacer(Modifier.height(20.dp))
                PrimaryButton("登录", onClick = { authVm.login(username, password) }, loading = submitting)
                Spacer(Modifier.height(16.dp))
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    if (meta?.smsEnabled == true) {
                        SecondaryButton("短信登录", onClick = { nav.smsLogin() })
                        SecondaryButton("忘记密码", onClick = { nav.resetPassword() })
                    }
                    SecondaryButton("注册账号", onClick = { nav.register() })
                }
            }
            Spacer(Modifier.height(30.dp))
        }
    }

    val alert = deviceAlert
    if (alert != null) {
        AlertDialog(
            onDismissRequest = { authVm.dismissDeviceAlert() },
            title = { Text(if (alert.newDevice == true) "新设备登录提醒" else "设备信任提醒") },
            text = { Text(alert.message ?: "检测到新设备登录，请确认是否为本人操作。") },
            confirmButton = {
                TextButton(onClick = { authVm.confirmDeviceAlert() }) { Text("这是我本人") }
            },
            dismissButton = {
                TextButton(onClick = { authVm.dismissDeviceAlert() }) { Text("稍后处理") }
            }
        )
    }
}

@Composable
fun SmsLoginScreen(authVm: AuthViewModel, nav: AppNav) {
    val context = LocalContext.current
    var phone by remember { mutableStateOf("") }
    var code by remember { mutableStateOf("") }
    var countdown by remember { mutableIntStateOf(0) }
    val submitting by authVm.submitting.collectAsState()
    CountdownEffect(countdown) { countdown = it }

    PageScaffold(title = "短信登录", onBack = { nav.back() }) { padding ->
        Column(
            Modifier.padding(padding).fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(PagePadding)
        ) {
            SectionCard {
                AuthField("手机号", phone, { phone = it }, keyboardType = KeyboardType.Phone, icon = Icons.Filled.Phone)
                Spacer(Modifier.height(12.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.weight(1f)) {
                        AuthField("验证码", code, { code = it }, keyboardType = KeyboardType.Number, icon = Icons.Filled.Send)
                    }
                    Spacer(Modifier.width(10.dp))
                    SendCodeButton(phone, countdown) {
                        if (!PHONE_REGEX.matches(phone.trim())) {
                            context.toast("请输入正确手机号")
                        } else {
                            authVm.sendOtp(phone, "login")
                            countdown = 60
                        }
                    }
                }
                Spacer(Modifier.height(20.dp))
                PrimaryButton("登录", onClick = {
                    if (!PHONE_REGEX.matches(phone.trim())) context.toast("请输入正确手机号")
                    else authVm.smsLogin(phone, code)
                }, loading = submitting)
                Spacer(Modifier.height(12.dp))
                SecondaryButton("密码登录", onClick = { nav.back() }, modifier = Modifier.fillMaxWidth())
            }
        }
    }
}

@Composable
fun RegisterScreen(authVm: AuthViewModel, nav: AppNav) {
    val context = LocalContext.current
    var username by remember { mutableStateOf("") }
    var realName by remember { mutableStateOf("") }
    var phone by remember { mutableStateOf("") }
    var password by remember { mutableStateOf("") }
    var confirm by remember { mutableStateOf("") }
    val submitting by authVm.submitting.collectAsState()

    PageScaffold(title = "注册", onBack = { nav.back() }) { padding ->
        Column(
            Modifier.padding(padding).fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(PagePadding)
        ) {
            SectionCard {
                AuthField("用户名", username, { username = it }, icon = Icons.Filled.AccountCircle)
                Spacer(Modifier.height(12.dp))
                AuthField("姓名", realName, { realName = it }, icon = Icons.Filled.Person)
                Spacer(Modifier.height(12.dp))
                AuthField("手机号", phone, { phone = it }, keyboardType = KeyboardType.Phone, icon = Icons.Filled.Phone)
                Spacer(Modifier.height(12.dp))
                AuthField("密码", password, { password = it }, password = true, icon = Icons.Filled.Lock)
                Spacer(Modifier.height(12.dp))
                AuthField("确认密码", confirm, { confirm = it }, password = true, icon = Icons.Filled.Lock)
                Spacer(Modifier.height(20.dp))
                PrimaryButton("注册", onClick = {
                    when {
                        username.isBlank() -> context.toast("请输入用户名")
                        !PHONE_REGEX.matches(phone.trim()) -> context.toast("请输入正确手机号")
                        password.isBlank() -> context.toast("请输入密码")
                        password != confirm -> context.toast("两次密码不一致")
                        else -> authVm.register(username, password, realName, phone)
                    }
                }, loading = submitting)
                Spacer(Modifier.height(12.dp))
                SecondaryButton("已有账号？去登录", onClick = { nav.login() }, modifier = Modifier.fillMaxWidth())
            }
        }
    }
}

@Composable
fun ResetPasswordScreen(authVm: AuthViewModel, nav: AppNav) {
    val context = LocalContext.current
    var phone by remember { mutableStateOf("") }
    var code by remember { mutableStateOf("") }
    var password by remember { mutableStateOf("") }
    var countdown by remember { mutableIntStateOf(0) }
    val submitting by authVm.submitting.collectAsState()
    CountdownEffect(countdown) { countdown = it }

    PageScaffold(title = "重置密码", onBack = { nav.back() }) { padding ->
        Column(
            Modifier.padding(padding).fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(PagePadding)
        ) {
            SectionCard {
                AuthField("手机号", phone, { phone = it }, keyboardType = KeyboardType.Phone, icon = Icons.Filled.Phone)
                Spacer(Modifier.height(12.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.weight(1f)) {
                        AuthField("验证码", code, { code = it }, keyboardType = KeyboardType.Number, icon = Icons.Filled.Send)
                    }
                    Spacer(Modifier.width(10.dp))
                    SendCodeButton(phone, countdown) {
                        if (!PHONE_REGEX.matches(phone.trim())) {
                            context.toast("请输入正确手机号")
                        } else {
                            authVm.sendOtp(phone, "reset")
                            countdown = 60
                        }
                    }
                }
                Spacer(Modifier.height(12.dp))
                AuthField("新密码", password, { password = it }, password = true, icon = Icons.Filled.Lock)
                Spacer(Modifier.height(20.dp))
                PrimaryButton("重置密码", onClick = {
                    if (!PHONE_REGEX.matches(phone.trim())) context.toast("请输入正确手机号")
                    else authVm.resetPassword(phone, code, password)
                }, loading = submitting)
            }
        }
    }
}

@Composable
fun TenantScreen(authVm: AuthViewModel, nav: AppNav) {
    val tenants by authVm.tenants.collectAsState()
    val submitting by authVm.submitting.collectAsState()
    LaunchedEffect(Unit) { authVm.loadTenants() }

    PageScaffold(title = "选择机构") { padding ->
        Column(
            Modifier.padding(padding).fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(PagePadding)
        ) {
            if (tenants.isEmpty()) {
                Box(
                    Modifier.fillMaxWidth().padding(vertical = 20.dp)
                ) {
                    Text("当前账号尚未加入任何机构，请联系机构管理员邀请。", fontSize = 13.sp, color = Tokens.TextSecondary, lineHeight = 22.sp)
                }
            }
            tenants.forEach { tenant ->
                SectionCard(Modifier.padding(bottom = 10.dp)) {
                    Row(
                        Modifier.fillMaxWidth().clickable { authVm.switchTenant(tenant.tenantId) },
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        IconTile(Icons.Filled.Person, Tokens.Primary, Tokens.PrimarySoft)
                        Spacer(Modifier.width(12.dp))
                        Column(Modifier.weight(1f)) {
                            Text(tenant.tenantName, fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
                            Text(tenant.tenantCode, fontSize = 12.sp, color = Tokens.TextSecondary)
                        }
                        Text("›", fontSize = 20.sp, color = Tokens.TextTertiary)
                    }
                }
            }
            if (submitting) {
                Spacer(Modifier.height(12.dp))
                CircularProgressIndicator(color = Tokens.Primary)
            }
            Spacer(Modifier.height(16.dp))
            SecondaryButton("退出登录", onClick = { authVm.logout() }, modifier = Modifier.fillMaxWidth())
        }
    }
}
