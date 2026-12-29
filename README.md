# Chaos & Order (沌序科技) AI Agent Plugins

面向国内外主流 AI 智能体编程平台的**统一插件集市与多端适配仓库（Monorepo）**。一套核心能力（Remote OIDC MCP + `SKILL.md` + 安全护栏 + 品牌光棱徽标），现已原生适配 **20+ 主流智能体平台 + 4 大原生 Marketplace + Agent Skills 开放标准**。

## 插件目录

| 插件 ID | 名称 | 状态 | 核心能力 | 服务端点 |
| --- | --- | --- | --- | --- |
| [`zkdx-docs-studio`](./plugins/zkdx-docs-studio/) | 沌序科技 Docs Studio (Beta) | 公测中（`v2.0.0-beta.5`） | OpenID 认证 `oidc-provider`（OAuth 2.1）、22 个全量 MCP 工具 + 2 项规范资源（含三层目录 CRUD、一步建栏建页、全套 10 类 MDX 原语 + 16 架构图硬性风格锁、历史/媒体/反馈/审计）、`confirmationToken` 单次防篡改二段确认护栏 | https://developers.sys-forge.com/studio/api/mcp |

## 支持的 20+ 主流智能体平台矩阵

### 一、原生插件集市 & 扩展体系（海外主力，6 个）
| 平台 | 适配形式 | 一键安装方式 |
| --- | --- | --- |
| **Google Antigravity** | 原生 `plugin.json` + `mcp_config.json` + `rules/AGENTS.md` | `scripts/install.ps1 -Target antigravity` |
| **Claude Code 2.1+** | 根 `.claude-plugin/marketplace.json` + `.claude-plugin/plugin.json` | `claude plugin install zkdx-docs-studio --marketplace ShuraArmor/zkdx-agent-plugins` |
| **OpenAI Codex 0.157+** | 根 `.agents/plugins/marketplace.json` + `.codex-plugin/plugin.json` + `openai.yaml` + PNG | `codex plugin marketplace add ShuraArmor/zkdx-agent-plugins && codex plugin add zkdx-docs-studio@zkdx-agent-plugins` |
| **Cursor** | 根 `.cursor-plugin/marketplace.json` + `.cursor-plugin/plugin.json` + `.cursor/rules/*.mdc` | Cursor Marketplace 添加本仓库，或 `scripts/install.ps1 -Target cursor` |
| **VS Code / GitHub Copilot** | 根 `.github/plugin/marketplace.json` + 开放标准 `mcp.json` + `.vscode/mcp.json` | VS Code Agent Customizations 添加本仓库，或 `scripts/install.ps1 -Target vscode -Workspace <dir>` |
| **Google Gemini CLI** | 原生 `gemini-extension.json`（含 `skills` + `contextFileName` + `httpUrl`） | `gemini extensions link ./plugins/zkdx-docs-studio` 或 `scripts/install.ps1 -Target gemini` |

### 二、国内主流大厂 AI 智能体平台（7 个）
| 平台 | 出品方 | 适配形式 | 一键安装 |
| --- | --- | --- | --- |
| **ZCode** | 智谱 AI | 原生 `.zcode-plugin/plugin.json` + `.mcp.json`（Streamable HTTP + OAuth）+ `.zcode/rules.md` | `-Target zcode` |
| **Trae** | 字节跳动 | `.trae/mcp.json` + `.trae/rules/` + `.trae/skills/` | `-Target trae` |
| **Qoder**（原通义灵码） | 阿里云 | 原生 `.qoder-plugin/plugin.json` + `.qoder/rules/` + `.qoder/skills/` | `-Target qoder` |
| **Qwen Code CLI** | 阿里开源 | 原生 `qwen-extension.json` + `~/.qwen/settings.json` + `.qwen/skills/` | `-Target qwen` |
| **CodeBuddy** | 腾讯云 | `.codebuddy/mcp.json` + `.codebuddy/rules/` + `.codebuddy/skills/` | `-Target codebuddy` |
| **Kimi Code CLI** | 月之暗面 | `~/.kimi-code/mcp.json` + `.agents/skills/` | `-Target kimi` |
| **Comate（文心快码）** | 百度 | `.comate/mcp.json` + `.comate/rules/` | `-Target comate` |

### 三、全球主流 IDE / 开源终端 / 个人 Agent（7+ 个）
| 平台 | 适配形式 | 一键安装 |
| --- | --- | --- |
| **Windsurf（Codeium / Devin Desktop）** | `~/.codeium/windsurf/mcp_config.json`（`serverUrl`）+ `.windsurf/rules/*.md`（`trigger:`）+ skills | `-Target windsurf` |
| **OpenCode (`opencode.ai`)** | `~/.config/opencode/opencode.json`（`mcp.servers`, `type: "remote"`）+ skills | `-Target opencode` |
| **Cline**（+ **Roo Code** 兼容） | `~/.cline/data/settings/cline_mcp_settings.json`（`type: "streamableHttp"`）+ `.clinerules/`；Roo 用 `.roo/mcp.json`（`type: "streamable-http"`） | `-Target cline` / `-Target roo` |
| **Kiro（AWS）** | 原生 Kiro Power `POWER.md`（带 `keywords` 按需激活）+ `mcp.json` | `-Target kiro` |
| **OpenClaw** | 原生 `openclaw.plugin.json` + `~/.openclaw/openclaw.json` | `-Target openclaw` |
| **Zed** | `settings.json` → `context_servers`（原生 OAuth 认证按钮） | `-Target zed` |
| **Block Goose** | `config.yaml` → `extensions`（`type: streamable_http`, `uri`） | `-Target goose` |
| **JetBrains AI / Junie** | `.junie/skills/` + `.junie/mcp.json` | `-Target junie` |

### 四、通用开放生态（一次覆盖其余 40+ 工具）
```bash
# Agent Skills 开放标准（兼容 Amp、Factory Droid、Augment、Continue、Warp 等 40+ 工具）
npx skills add ShuraArmor/zkdx-agent-plugins
```

---

## 快速安装与卸载

### 1. 自动探测本机已装平台一键安装（推荐）

```powershell
# Windows PowerShell：自动检测本机已装了哪些智能体，只装本机有的
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target auto

# 指定单个平台安装 / 卸载（支持全部 22 个目标）
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target zcode
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target cursor -Workspace D:\path\to\project
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target antigravity -Uninstall
```

```bash
# macOS / Linux：自动检测本机已装平台
./scripts/install.sh --target auto

# 指定单个平台安装 / 卸载
./scripts/install.sh --target claude
./scripts/install.sh --target zcode
./scripts/install.sh --target opencode --uninstall
```

### 2. 原生 GitHub 集市零克隆安装（Claude Code / Codex）

```bash
# Claude Code (2.1+)
claude plugin install zkdx-docs-studio --marketplace ShuraArmor/zkdx-agent-plugins

# OpenAI Codex (0.157+)
codex plugin marketplace add ShuraArmor/zkdx-agent-plugins
codex plugin add zkdx-docs-studio@zkdx-agent-plugins
codex mcp login zkdx-docs-studio
```

---

## 仓库结构

```text
zkdx-agent-plugins/
├── .claude-plugin/marketplace.json      # Claude Code 2.1 官方集市索引
├── .agents/plugins/marketplace.json     # OpenAI Codex 官方集市索引
├── .cursor-plugin/marketplace.json      # Cursor 官方集市索引（严格 Schema）
├── .github/plugin/marketplace.json      # VS Code / GitHub Copilot 官方集市索引
├── skills/docs-studio-authoring/SKILL.md # Agent Skills 根镜像（供 npx skills add 自动发现，CI 强一致）
├── plugins/
│   └── zkdx-docs-studio/                # 沌序科技 Docs Studio 多平台插件包
│       ├── plugin.json                  # Antigravity 主清单（严格白名单字段）
│       ├── mcp_config.json              # Antigravity 远程 Streamable HTTP MCP
│       ├── mcp.json                     # Agent Plugins 1.0 / Copilot / Kiro 便携 MCP 清单
│       ├── .mcp.json                    # Claude Code / Codex / Cursor / ZCode 共享 MCP 清单
│       ├── .claude-plugin/plugin.json   # Claude Code 插件清单
│       ├── .codex-plugin/plugin.json    # OpenAI Codex 插件清单（含完整 interface + PNG）
│       ├── .cursor-plugin/plugin.json   # Cursor 插件清单（含 rules/skills/mcpServers）
│       ├── .zcode-plugin/plugin.json    # 智谱 ZCode 原生插件清单
│       ├── .qoder-plugin/plugin.json    # 阿里 Qoder 原生插件清单
│       ├── gemini-extension.json        # Google Gemini CLI 扩展清单
│       ├── qwen-extension.json          # 阿里 Qwen Code CLI 扩展清单
│       ├── openclaw.plugin.json         # OpenClaw 原生插件清单
│       ├── POWER.md                     # AWS Kiro Power 清单（关键词按需加载）
│       ├── .cursor/rules/               # Cursor MDC 规则
│       ├── .windsurf/rules/             # Windsurf trigger 规则
│       ├── .zcode/rules.md              # ZCode 项目规则
│       ├── rules/AGENTS.md              # 单一真相源通用护栏（无 frontmatter）
│       ├── skills/docs-studio-authoring/# 共享 SKILL.md + Codex agents/openai.yaml
│       ├── clients/                     # 全套 18 份平台专属配置模板（JSON / TOML / YAML）
│       ├── assets/                      # 官方曜黑光棱徽标（logo.svg + 512px logo.png）
│       └── README.md
├── scripts/
│   ├── validate-plugins.mjs             # 4 集市 + 9 清单 + 18 模板 + 版本一致性 + 密钥扫描 CI 校验器
│   ├── install.ps1                      # Windows 22 目标 + auto 自动探测安装/卸载器
│   └── install.sh                       # macOS / Linux 22 目标 + auto 自动探测安装/卸载器
└── docs/platform-adapters.md            # 多平台适配原理与协议矩阵深度文档
```

## 校验与开发

```bash
# 1. 仓库内置全平台合约校验（零外部依赖）
npm test

# 2. 官方 CLI 严格校验（如本机已安装对应 CLI）
claude plugin validate --strict .
claude plugin validate --strict ./plugins/zkdx-docs-studio
agy plugin validate --strict "$HOME/.gemini/config/plugins/zkdx-docs-studio"
```

更多关于多平台清单对照、OpenID `oidc-provider` 自动发现原理以及如何向本仓库扩展新插件的说明，请阅读 [docs/platform-adapters.md](./docs/platform-adapters.md)。
