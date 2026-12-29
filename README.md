# Chaos & Order (沌序科技) AI Agent Plugins

面向主流 AI 智能体平台的**统一插件与适配仓库（Monorepo）**。一套核心能力（Remote MCP + Skill + 安全护栏 + 品牌光棱徽标），同时适配 **Antigravity、Claude Code、Cursor、Gemini CLI、OpenAI Codex CLI 与 VS Code Copilot**。

## 插件目录

| 插件 ID | 名称 | 状态 | 核心能力 | 服务端点 |
| --- | --- | --- | --- | --- |
| [`zkdx-docs-studio`](./plugins/zkdx-docs-studio/) | 沌序科技 Docs Studio (Beta) | 公测中（`v2.0.0-beta.3`） | OpenID 认证 `oidc-provider`（OAuth 2.1）、22 个全量 MCP 工具 + 2 项规范资源（含三层目录 CRUD、一步建栏建页、全套 10 类 MDX 原语硬性风格锁、历史/媒体/反馈/审计）、`confirmationToken` 单次防篡改二段确认护栏 | https://developers.sys-forge.com/studio/api/mcp |

## 快速安装与卸载

### Windows (PowerShell)

```powershell
# 1. 安装到 Antigravity（推荐，默认目标）
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target antigravity

# 卸载 Antigravity 本地插件
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target antigravity -Uninstall

# 2. 其他智能体平台
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target cursor
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target vscode -Workspace D:\path\to\project
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target codex
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target claude
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target gemini
```

### macOS / Linux

```bash
./scripts/install.sh --target antigravity
./scripts/install.sh --target antigravity --uninstall
./scripts/install.sh --target cursor
./scripts/install.sh --target codex
```

## 仓库结构

```text
zkdx-agent-plugins/
├── plugins/
│   └── zkdx-docs-studio/            # 沌序科技 Docs Studio v2.0 多平台插件包
│       ├── plugin.json              # Antigravity 主清单（严格白名单字段）
│       ├── mcp_config.json          # Antigravity 远程 Streamable HTTP MCP 配置
│       ├── .claude-plugin/          # Claude Code 插件清单
│       ├── .cursor-plugin/          # Cursor 插件清单
│       ├── .cursor/rules/           # Cursor MDC 规则
│       ├── .mcp.json                # Claude Code / Cursor 通用 MCP 清单
│       ├── gemini-extension.json    # Gemini CLI 扩展清单
│       ├── clients/                 # Codex TOML / Cursor / VS Code 配置片段
│       ├── assets/logo.svg          # 官方曜黑光棱矢量徽标（浅色/深色高对比适配）
│       ├── rules/AGENTS.md          # 通用无 frontmatter 安全护栏
│       ├── skills/                  # 共享 SKILL.md 工作流
│       └── README.md                # 插件面向用户的说明文档
├── scripts/
│   ├── validate-plugins.mjs         # 全平台清单、版本一致性、SVG 安全、frontmatter 与密钥校验器
│   ├── install.ps1                  # Windows 跨平台安装/卸载脚本
│   └── install.sh                   # macOS / Linux 跨平台安装/卸载脚本
├── docs/
│   └── platform-adapters.md         # 六大平台插件机制、Antigravity 管理界面原理与扩展规范
└── package.json
```

## 校验与开发

```bash
# 运行全仓库插件清单、跨平台版本一致性与安全规范校验（零外部依赖）
npm test
```

更多关于 Antigravity 插件管理界面渲染机制、OpenID `oidc-provider` 自动发现原理以及如何向本仓库扩展新插件的说明，请阅读 [docs/platform-adapters.md](./docs/platform-adapters.md)。
