# Chaos & Order (沌序科技) AI Agent Plugins

沌序科技（Chaos & Order）AI 编程工具插件仓库。仓库内维护统一的远程 MCP 配置、`SKILL.md`、使用规则与图标资源，同时提供各主流智能体平台的清单和安装脚本。

## 包含插件

| 插件 ID | 名称 | 版本 | 说明 | MCP 地址 |
| --- | --- | --- | --- | --- |
| [`zkdx-docs-studio`](./plugins/zkdx-docs-studio/) | 沌序科技 Docs Studio (Beta) | `2.0.0-beta.6` | 通过 OAuth 2.1（OIDC）连接 Docs Studio 远程 MCP（22 个工具、2 项只读资源），按 `owner` / `admin` / `editor` 三级角色读写开发者文档、调整三层目录、校验 MDX 格式、查看历史与反馈，以及提审或二次确认发布 | https://developers.sys-forge.com/studio/api/mcp |

## 支持的平台

### 插件市场与原生扩展（6 个）

| 平台 | 适配方式 | 安装命令 |
| --- | --- | --- |
| **Google Antigravity** | `plugin.json`、`mcp_config.json`、`rules/AGENTS.md` | `scripts/install.ps1 -Target antigravity` |
| **Claude Code 2.1+** | `.claude-plugin/marketplace.json`、`.claude-plugin/plugin.json` | `claude plugin install zkdx-docs-studio --marketplace ShuraArmor/zkdx-agent-plugins` |
| **OpenAI Codex 0.157+** | `.agents/plugins/marketplace.json`、`.codex-plugin/plugin.json`、`openai.yaml` | `codex plugin marketplace add ShuraArmor/zkdx-agent-plugins && codex plugin add zkdx-docs-studio@zkdx-agent-plugins` |
| **Cursor** | `.cursor-plugin/marketplace.json`、`.cursor-plugin/plugin.json`、`.cursor/rules/*.mdc` | 在 Cursor Marketplace 添加本仓库，或运行 `-Target cursor` |
| **VS Code / GitHub Copilot** | `.github/plugin/marketplace.json`、`mcp.json`、`.vscode/mcp.json` | 在 Agent Customizations 添加本仓库，或运行 `-Target vscode -Workspace <dir>` |
| **Google Gemini CLI** | `gemini-extension.json` | `gemini extensions link ./plugins/zkdx-docs-studio` 或 `-Target gemini` |

### 国内平台（7 个）

| 平台 | 出品方 | 适配文件 | 安装参数 |
| --- | --- | --- | --- |
| **ZCode** | 智谱 AI | `.zcode-plugin/plugin.json`、`.mcp.json`、`~/.zcode/cli/config.json`（`mcp.servers`） | `zcode plugins marketplace add ShuraArmor/zkdx-agent-plugins && zcode plugins install zkdx-docs-studio@zkdx-agent-plugins` 或 `-Target zcode` |
| **Trae** | 字节跳动 | `.trae/mcp.json`、`.trae/rules/`、`.trae/skills/` | `-Target trae` |
| **Qoder**（原通义灵码） | 阿里云 | `.qoder-plugin/plugin.json`、`.qoder/rules/`、`.qoder/skills/` | `-Target qoder` |
| **Qwen Code CLI** | 阿里开源 | `qwen-extension.json`、`~/.qwen/settings.json`、`.qwen/skills/` | `-Target qwen` |
| **CodeBuddy** | 腾讯云 | `.codebuddy/mcp.json`、`.codebuddy/rules/`、`.codebuddy/skills/` | `-Target codebuddy` |
| **Kimi Code CLI** | 月之暗面 | `~/.kimi-code/mcp.json`、`.agents/skills/` | `-Target kimi` |
| **Comate（文心快码）** | 百度 | `.comate/mcp.json`、`.comate/rules/` | `-Target comate` |

### 其他 IDE 与终端工具（8 个）

| 平台 | 适配文件 | 安装参数 |
| --- | --- | --- |
| **Windsurf** | `~/.codeium/windsurf/mcp_config.json`（`serverUrl`）、`.windsurf/rules/*.md` | `-Target windsurf` |
| **OpenCode** | `~/.config/opencode/opencode.json`（`mcp.servers`, `type: "remote"`） | `-Target opencode` |
| **Cline** / **Roo Code** | `~/.cline/data/settings/cline_mcp_settings.json` / `.roo/mcp.json` | `-Target cline` / `-Target roo` |
| **Kiro（AWS）** | `POWER.md`、`mcp.json` | `-Target kiro` |
| **OpenClaw** | `openclaw.plugin.json`、`~/.openclaw/openclaw.json` | `-Target openclaw` |
| **Zed** | `settings.json` → `context_servers` | `-Target zed` |
| **Block Goose** | `config.yaml` → `extensions`（`type: streamable_http`） | `-Target goose` |
| **JetBrains AI / Junie** | `.junie/skills/`、`.junie/mcp.json` | `-Target junie` |

### Agent Skills 通用安装

兼容 Amp、Factory Droid、Augment、Continue、Warp 等支持开放 Skill 标准的工具：

```bash
npx skills add ShuraArmor/zkdx-agent-plugins
```

## 安装与卸载

### 通过脚本安装（自动检测本机已装工具）

```powershell
# Windows PowerShell：只为本机已安装的平台配置插件
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target auto

# 指定单个平台安装或卸载
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target zcode
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target cursor -Workspace D:\path\to\project
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target antigravity -Uninstall
```

```bash
# macOS / Linux
./scripts/install.sh --target auto

# 指定单个平台安装或卸载
./scripts/install.sh --target claude
./scripts/install.sh --target zcode
./scripts/install.sh --target opencode --uninstall
```

### 从 GitHub 自建市场直接安装（Claude Code / Codex / ZCode）

以下三款工具均支持直接把本 GitHub 仓库当作自建插件市场拉取，无需上架官方应用商店：

```bash
# Claude Code (2.1+) — 终端单行安装（自动添加本仓库市场并安装）
claude plugin install zkdx-docs-studio --marketplace ShuraArmor/zkdx-agent-plugins

# OpenAI Codex (0.157+)
codex plugin marketplace add ShuraArmor/zkdx-agent-plugins
codex plugin add zkdx-docs-studio@zkdx-agent-plugins
codex mcp login zkdx-docs-studio

# 智谱 ZCode (0.18+)
zcode plugins marketplace add ShuraArmor/zkdx-agent-plugins
zcode plugins install zkdx-docs-studio@zkdx-agent-plugins
```

## 仓库目录

```text
zkdx-agent-plugins/
├── .claude-plugin/marketplace.json       # Claude Code 市场索引
├── .agents/plugins/marketplace.json      # OpenAI Codex 市场索引
├── .cursor-plugin/marketplace.json       # Cursor 市场索引
├── .github/plugin/marketplace.json       # VS Code / GitHub Copilot 市场索引
├── skills/docs-studio-authoring/SKILL.md # 根级 Skill 副本（供 npx skills add 读取）
├── plugins/
│   └── zkdx-docs-studio/
│       ├── plugin.json                   # Antigravity 插件清单
│       ├── mcp_config.json               # Antigravity 远程 MCP 配置
│       ├── mcp.json                      # Copilot / Kiro MCP 配置
│       ├── .mcp.json                     # Claude Code / Codex / Cursor / ZCode 共享 MCP 配置
│       ├── .claude-plugin/plugin.json    # Claude Code 清单
│       ├── .codex-plugin/plugin.json     # OpenAI Codex 清单
│       ├── .cursor-plugin/plugin.json    # Cursor 清单
│       ├── .zcode-plugin/plugin.json     # 智谱 ZCode 清单
│       ├── .qoder-plugin/plugin.json     # 阿里 Qoder 清单
│       ├── gemini-extension.json         # Gemini CLI 扩展清单
│       ├── qwen-extension.json           # Qwen Code CLI 扩展清单
│       ├── openclaw.plugin.json          # OpenClaw 清单
│       ├── POWER.md                      # AWS Kiro Power 清单
│       ├── .cursor/rules/                # Cursor 规则（MDC）
│       ├── .windsurf/rules/              # Windsurf 规则
│       ├── .zcode/rules.md               # ZCode 规则
│       ├── rules/AGENTS.md               # 通用使用规则（纯 Markdown）
│       ├── skills/docs-studio-authoring/ # SKILL.md 与 Codex openai.yaml
│       ├── clients/                      # 各平台配置模板（JSON / TOML / YAML）
│       ├── assets/                       # 图标文件（logo.svg 与 512px logo.png）
│       └── README.md
├── scripts/
│   ├── validate-plugins.mjs              # 清单格式、版本一致性和密钥泄露检查脚本
│   ├── test-install.mjs                  # 跨平台沙箱安装/卸载集成测试脚本
│   ├── install.ps1                       # Windows 安装/卸载脚本
│   └── install.sh                        # macOS / Linux 安装/卸载脚本
└── docs/platform-adapters.md             # 平台清单对照与适配说明
```

## 本地校验

```bash
# 运行仓库校验脚本与沙箱安装/卸载测试（仅依赖 Node.js）
npm test
npm run test:install

# 若本机已安装对应 CLI，可补充运行严格校验
claude plugin validate --strict .
claude plugin validate --strict ./plugins/zkdx-docs-studio
agy plugin validate --strict "$HOME/.gemini/config/plugins/zkdx-docs-studio"
zcode plugins validate .
```

各平台配置字段差异和鉴权说明见 [docs/platform-adapters.md](./docs/platform-adapters.md)。
