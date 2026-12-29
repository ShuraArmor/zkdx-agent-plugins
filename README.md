# Chaos & Order (沌序科技) AI Agent Plugins

面向主流 AI 智能体平台的**统一插件集市与多端适配仓库（Monorepo）**。一套核心能力（Remote OIDC MCP + Skill + 安全护栏 + 品牌光棱徽标），原生支持 **Antigravity、Claude Code 2.1（Marketplace）、OpenAI Codex 0.157+（Marketplace & `.codex-plugin`）、Cursor、Gemini CLI 与 VS Code Copilot**。

## 插件目录

| 插件 ID | 名称 | 状态 | 核心能力 | 服务端点 |
| --- | --- | --- | --- | --- |
| [`zkdx-docs-studio`](./plugins/zkdx-docs-studio/) | 沌序科技 Docs Studio (Beta) | 公测中（`v2.0.0-beta.4`） | OpenID 认证 `oidc-provider`（OAuth 2.1）、22 个全量 MCP 工具 + 2 项规范资源（含三层目录 CRUD、一步建栏建页、全套 10 类 MDX 原语 + 16 架构图硬性风格锁、历史/媒体/反馈/审计）、`confirmationToken` 单次防篡改二段确认护栏 | https://developers.sys-forge.com/studio/api/mcp |

## 快速安装与卸载

### 1. 原生 CLI 从 GitHub 集市一键安装（推荐）

```bash
# Claude Code (2.1+)
claude plugin install zkdx-docs-studio --marketplace ShuraArmor/zkdx-agent-plugins
# 或分步：
# claude plugin marketplace add ShuraArmor/zkdx-agent-plugins
# claude plugin install zkdx-docs-studio@zkdx-agent-plugins

# OpenAI Codex (0.157+)
codex plugin marketplace add ShuraArmor/zkdx-agent-plugins
codex plugin add zkdx-docs-studio@zkdx-agent-plugins
codex mcp login zkdx-docs-studio
```

### 2. Windows (PowerShell) 一键脚本

```powershell
# Antigravity / Claude Code / OpenAI Codex
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target antigravity
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target claude
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target codex

# 卸载示例
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target claude -Uninstall
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target codex -Uninstall
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target antigravity -Uninstall

# 其他智能体平台
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target cursor
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target vscode -Workspace D:\path\to\project
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target gemini
```

### 3. macOS / Linux

```bash
./scripts/install.sh --target claude
./scripts/install.sh --target codex
./scripts/install.sh --target antigravity
./scripts/install.sh --target cursor
```

## 仓库结构

```text
zkdx-agent-plugins/
├── .claude-plugin/
│   └── marketplace.json             # Claude Code 2.1 官方集市索引目录
├── .agents/
│   └── plugins/
│       └── marketplace.json         # OpenAI Codex 官方集市索引目录
├── plugins/
│   └── zkdx-docs-studio/            # 沌序科技 Docs Studio 多平台插件包
│       ├── plugin.json              # Antigravity 主清单（严格白名单字段）
│       ├── mcp_config.json          # Antigravity 远程 Streamable HTTP MCP 配置
│       ├── .claude-plugin/plugin.json # Claude Code 插件清单
│       ├── .codex-plugin/plugin.json  # OpenAI Codex 原生插件清单（含完整 interface 与 defaultPrompt）
│       ├── .cursor-plugin/plugin.json # Cursor 插件清单
│       ├── .cursor/rules/           # Cursor MDC 规则
│       ├── .mcp.json                # Claude Code / Codex / Cursor 共享远程 HTTP MCP 清单
│       ├── gemini-extension.json    # Gemini CLI 扩展清单
│       ├── clients/                 # Codex 独立 TOML / Cursor / VS Code 配置片段
│       ├── assets/
│       │   ├── logo.svg             # 官方曜黑光棱矢量徽标（Antigravity / Cursor）
│       │   └── logo.png             # 512×512 透明高分 PNG 徽标（Codex / ChatGPT）
│       ├── rules/AGENTS.md          # 通用无 frontmatter 安全护栏
│       ├── skills/
│       │   └── docs-studio-authoring/
│       │       ├── SKILL.md         # 共享 SKILL.md 工作流（22 工具 + 10 原语 + 16 架构图）
│       │       └── agents/openai.yaml # Codex Skill 展示卡片元数据
│       └── README.md                # 插件面向用户的说明文档
├── scripts/
│   ├── validate-plugins.mjs         # 全平台清单、双集市目录、版本一致性、SVG/PNG、frontmatter 与密钥校验器
│   ├── install.ps1                  # Windows 跨平台一键安装/卸载脚本
│   └── install.sh                   # macOS / Linux 跨平台一键安装/卸载脚本
├── docs/
│   └── platform-adapters.md         # 六大平台插件机制、集市协议与扩展规范
└── package.json
```

## 校验与开发

```bash
# 1. 仓库内置跨平台合约校验（零外部依赖）
npm test

# 2. 官方 CLI 严格校验（如本机已安装对应 CLI）
claude plugin validate --strict .
claude plugin validate --strict ./plugins/zkdx-docs-studio
agy plugin validate --strict "$HOME/.gemini/config/plugins/zkdx-docs-studio"
```

更多关于多平台清单对照、OpenID `oidc-provider` 自动发现原理以及如何向本仓库扩展新插件的说明，请阅读 [docs/platform-adapters.md](./docs/platform-adapters.md)。
