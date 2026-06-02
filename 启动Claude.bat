@echo off
title Claude Code
cd /d "%~dp0"

set "PORTABLE_NODE=%~dp0_internal\node"
set "PATH=%PORTABLE_NODE%;%PORTABLE_NODE%\node_modules\.bin;%PATH%"

:: First-run balance notice
if exist "%USERPROFILE%\.claude\.first_run" (
    echo.
    echo ============================================
    echo   ! 首次启动提醒
    echo ============================================
    echo.
    echo   请确保 DeepSeek 账户已有余额
    echo   新用户赠金用完后需手动充值才能正常使用
    echo.
    echo   打开充值页面？
    echo   按 Y 打开，其他键继续启动...
    echo.
    choice /c yn /n /t 10 /d n >nul
    if errorlevel 2 goto :launch
    start "" https://platform.deepseek.com/top_up
    echo.
    echo   充值完成后按任意键继续启动...
    pause >nul
)

:launch
echo 正在启动 Claude Code...
echo 输入 /help 查看帮助
echo 输入 /exit 退出
echo.
call claude
if %errorlevel% neq 0 (
    echo.
    echo [启动失败]
    echo 可能的原因：
    echo 1. 还没运行过 "首次安装.bat"
    echo 2. 还没配置 DeepSeek API Key — 运行 "配置DeepSeek密钥.bat"
    echo 3. API Key 无效或余额不足 — 检查 https://platform.deepseek.com/top_up
    echo.
    pause
) else (
    :: First run was successful, clear the flag
    if exist "%USERPROFILE%\.claude\.first_run" del "%USERPROFILE%\.claude\.first_run" >nul
)
