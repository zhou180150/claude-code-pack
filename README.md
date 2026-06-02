# Claude Code 一键部署包

让中国大陆用户无需 VPN、无需 Node.js 基础，2 分钟完成 Claude Code 安装配置，通过 DeepSeek API 使用。

## 前置条件

- Windows 10/11 (64位)
- 能访问 `api.deepseek.com`
- DeepSeek 账号并 [充值](https://platform.deepseek.com/top_up)
- 在 [API Keys 页面](https://platform.deepseek.com/api_keys) 创建 Key（`sk-` 开头）

## 快速开始

### 方式一：下载预构建包

从 [Releases](https://github.com/zhou180150/claude-code-pack/releases) 下载最新版 ZIP，解压后：

1. 双击 `首次安装.bat` — 部署文件（约 2 秒）
2. 双击 `配置DeepSeek密钥.bat` — 粘贴你的 API Key
3. 双击 `启动Claude.bat` — 开始使用

### 方式二：自行构建

```powershell
# 需要先安装 Node.js
.\build-pack.ps1
```

构建脚本会自动：
- 从 npmmirror 安装 `@anthropic-ai/claude-code`
- 下载 Windows 原生二进制
- 打包到 `_internal/preinstalled/`
- 转换 .bat 为 GBK 编码（正确显示中文）
- 注入文件完整性哈希校验

## 目录结构

```
├── build-pack.ps1              # 构建脚本
├── 首次安装.bat                 # 安装脚本
├── 配置DeepSeek密钥.bat         # API Key 配置脚本
├── 启动Claude.bat              # 启动脚本
├── 使用说明.html                # 详细使用文档
├── qq_qr_base64.txt            # QQ 群二维码
└── _internal/
    ├── node/                   # Node.js 运行时（构建后生成）
    └── preinstalled/           # Claude Code 预装文件（构建后生成）
```

## 技术细节

- **API 后端**：DeepSeek (`api.deepseek.com/anthropic`)
- **模型映射**：`haiku` → `deepseek-v4-flash`，`opus/sonnet` → `deepseek-v4-pro`
- **完整性校验**：`首次安装.bat` 与 `使用说明.html` 互验 SHA256 哈希，防篡改
- **编码**：.bat 文件为 GBK (ANSI) + CRLF，兼容 Windows cmd.exe

## 交流反馈

QQ 群：877434378

## 免责声明

- Claude Code 版权归 [Anthropic](https://www.anthropic.com) 所有
- 本仓库仅提供自动化安装脚本，不包含 Claude Code 二进制文件（构建时从 npm 官方源下载）
- DeepSeek API 服务由 [DeepSeek](https://deepseek.com) 提供
