@echo off
title 配置 DeepSeek API 密钥
cd /d "%~dp0"
setlocal enabledelayedexpansion

echo ============================================
echo   配置 DeepSeek API 密钥
echo ============================================
echo.

:show_instructions
echo 第一步：获取你的 API Key
echo.
echo 正在打开 DeepSeek API 密钥页面...
start "" https://platform.deepseek.com/api_keys
echo 如果浏览器未自动打开，请手动访问：
echo   https://platform.deepseek.com/api_keys
echo.
echo 1. 登录后点击 "创建 API Key"（没有账号请先注册）
echo 2. 复制生成的 Key（以 sk- 开头）
echo.
goto :input_key

:show_instructions_short
echo 正在打开 DeepSeek API 密钥页面...
start "" https://platform.deepseek.com/api_keys
echo.

:input_key
echo 第二步：粘贴到下面并回车
echo.
set "API_KEY="
set /p API_KEY="API Key: "

:: Empty check
if "%API_KEY%"=="" (
    echo.
    echo [错误] 密钥不能为空！
    pause
    cls
    goto :show_instructions_short
)

:: Format check: must start with sk-
echo %API_KEY% | findstr /b "sk-" >nul
if %errorlevel% neq 0 (
    echo.
    echo [错误] Key 格式无效！
    echo 必须以 sk- 开头，你输入的前15个字符：%API_KEY:~0,15%
    echo.
    echo 请重新复制完整的 API Key
    pause
    cls
    goto :show_instructions_short
)

:: Length check: DeepSeek keys are sk- + 28+ chars, minimum ~30 total
if "%API_KEY:~29%"=="" (
    echo.
    echo [警告] Key 长度不足（当前仅 %API_KEY:~0,30% 字符）
    echo 正常 DeepSeek API Key 至少 30 个字符
    echo.
    set /p CONFIRM="确认使用此 Key？(Y/N): "
    if /i not "!CONFIRM!"=="Y" (
        cls
        goto :show_instructions_short
    )
)

:: Create .claude directory
if not exist "%USERPROFILE%\.claude" mkdir "%USERPROFILE%\.claude"

:: Backup old config
set "SETTINGS=%USERPROFILE%\.claude\settings.json"
if exist "%SETTINGS%" (
    copy "%SETTINGS%" "%SETTINGS%.bak" >nul
    echo 已备份旧配置到 settings.json.bak
)

:: Write config
(
echo {
echo   "env": {
echo     "ANTHROPIC_AUTH_TOKEN": "%API_KEY%",
echo     "ANTHROPIC_BASE_URL": "https://api.deepseek.com/anthropic",
echo     "ANTHROPIC_DEFAULT_HAIKU_MODEL": "deepseek-v4-flash",
echo     "ANTHROPIC_DEFAULT_OPUS_MODEL": "deepseek-v4-pro",
echo     "ANTHROPIC_DEFAULT_SONNET_MODEL": "deepseek-v4-pro",
echo     "ANTHROPIC_MODEL": "deepseek-v4-pro"
echo   }
echo }
) > "%SETTINGS%"

:: Validate Key via API
echo.
echo 正在验证 API Key 有效性...

curl -s -w "%%{http_code}" -H "Authorization: Bearer %API_KEY%" "https://api.deepseek.com/models" > "%TEMP%\ds_status.txt" 2>nul
set /p STATUS=<"%TEMP%\ds_status.txt"
del "%TEMP%\ds_status.txt" 2>nul

if "%STATUS%"=="200" (
    echo [OK] API Key 验证通过！
    goto :success
)
if "%STATUS%"=="401" (
    echo [失败] API Key 无效，请检查是否正确复制
    echo 状态码：401 Unauthorized
    echo.
    set /p RETRY="按 R 重新输入，其他键忽略并保存："
    if /i "!RETRY!"=="R" (
        cls
        goto :show_instructions_short
    )
    echo 配置已保存（Key 未验证通过），可稍后重新运行本脚本
    goto :done
)
:: Network error or other status
echo [警告] 无法验证（网络问题），配置已保存
echo 状态码：%STATUS%（200=正常，401=Key无效）
echo 启动 Claude Code 后可自行验证
goto :done

:success
:: Mark first-run for balance notice
echo 1 > "%USERPROFILE%\.claude\.first_run"

echo.
echo ============================================
echo   [OK] 配置完成！
echo.
echo   ! 重要提醒：
echo   请确保 DeepSeek 账户有余额
echo   新用户赠金用完后需要手动充值
echo   充值：https://platform.deepseek.com/top_up
echo.
echo   现在双击 "启动Claude.bat" 开始使用
echo ============================================
echo.
pause
exit /b 0

:done
echo.
echo ============================================
echo   已保存配置
echo   现在双击 "启动Claude.bat" 开始使用
echo ============================================
echo.
pause
