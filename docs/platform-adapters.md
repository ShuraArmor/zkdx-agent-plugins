# 多平台适配说明

本文说明 `zkdx-agent-plugins` 如何复用同一套远程 MCP、Skill、规则和图标去适配各主流 AI 编程工具，以及 Antigravity 等客户端的插件详情页数据来源。

---

## 1. Antigravity 插件详情页的渲染来源

插件包里没有前端页面代码，Antigravity 客户端按清单字段自动渲染管理页：

| 界面区域 | 数据来源 | 说明 |
| --- | --- | --- |
| 图标、名称、版本、简介、链接 | `plugin.json` | 仅读取白名单字段（`name`、`displayName`、`version`、`description`、`logo`、`author`、`homepage`、`repository`、`license`、`keywords`、`skills`、`suggestedPrompts`、`disabled`、`extensions`），未定义字段会被静默忽略 |
| 快捷提问卡片 | `plugin.json` → `suggestedPrompts` | 最多显示 3 条 |
| 启用 / 停用 / 卸载开关 | 客户端内置 | 由 Language Server 维护状态，切换后即时生效 |
| 账号授权区（Sign in / Connect） | Remote MCP + OAuth 2.1（OIDC） | 按标准协议自动触发登录（Gmail 等少数官方内置插件另走独立 CLI 机制） |
| 能力列表（Skills / Rules / MCP Tools） | `skills/`、`rules/AGENTS.md`、`mcp_config.json` | 扫描后按 `<plugin_dir>_<server_key>` 隔离工具命名空间 |

---

## 2. 鉴权方式与安全约束

1. **OAuth 2.1（OIDC）与备用 PAT**：
   - 服务端点 `https://developers.sys-forge.com/studio/api/mcp` 实现了 RFC 9728（受保护资源元数据）、RFC 8414（授权服务器元数据）与 RFC 7591（动态客户端注册），底层使用 `oidc-provider`。
   - Antigravity、Claude Code、OpenAI Codex、Cursor、VS Code Copilot、Gemini CLI、智谱 ZCode、Windsurf、OpenCode、Zed、Block Goose 在连接后均会自动拉起浏览器完成 OAuth 2.1 + PKCE S256 授权。
   - 如果客户端版本尚未支持 OAuth 弹窗（如部分版本的 Trae 或 Comate），可在 Docs Studio 个人中心生成个人令牌（`zkdx_pat_*`），在本地通过环境变量注入 `Authorization: Bearer ...`，不要把令牌写入仓库。
2. **高危操作二次确认（`confirmationToken`）**：
   - 服务端对 6 个线上变更操作要求先传 `confirm: false` 预检，返回 5 分钟有效的一次性 `confirmationToken`（绑定 `userId` 和参数 SHA-256 摘要）。
   - `rules/AGENTS.md`、`.cursor/rules/docs-studio.mdc`、`.windsurf/rules/docs-studio.md`、`.zcode/rules.md`、`POWER.md` 和 `skills/docs-studio-authoring/SKILL.md` 均包含这条约束，并由 `scripts/validate-plugins.mjs` 检查同步状态。

---

## 3. 各平台清单与配置字段对照

### 插件市场与原生扩展（6 个）

| 平台 | 插件清单 | 市场索引（仓库根） | MCP 配置键 | 规则与技能 |
| --- | --- | --- | --- | --- |
| **Antigravity** | `plugin.json` | 本地目录 / 官方市场 | `mcp_config.json`（`mcpServers.api.url`） | `rules/AGENTS.md`、`skills/` |
| **Claude Code 2.1+** | `.claude-plugin/plugin.json` | `.claude-plugin/marketplace.json` | `.mcp.json`（`type: "http", url`） | `rules/AGENTS.md`、`skills/` |
| **OpenAI Codex 0.157+** | `.codex-plugin/plugin.json` | `.agents/plugins/marketplace.json` | `.mcp.json` / `clients/codex-config.toml` | `skills/`、`agents/openai.yaml` |
| **Cursor** | `.cursor-plugin/plugin.json` | `.cursor-plugin/marketplace.json` | `.mcp.json` / `~/.cursor/mcp.json` | `.cursor/rules/*.mdc`、`.cursor/skills/` |
| **VS Code / Copilot** | `plugin.json`、`mcp.json` | `.github/plugin/marketplace.json` | `mcp.json`（`type: "streamable-http"`）/ `.vscode/mcp.json`（`servers`） | `skills/` |
| **Gemini CLI** | `gemini-extension.json` | Git 仓库地址 | 内联 `mcpServers.<id>.httpUrl` | `contextFileName: "rules/AGENTS.md"`、`skills` |

### 国内平台（7 个）

| 平台 | 插件清单 | MCP 配置文件与字段 | 规则与技能路径 |
| --- | --- | --- | --- |
| **智谱 ZCode** | `.zcode-plugin/plugin.json`（支持原生 `zcode plugins install`） | `.mcp.json` / `~/.zcode/cli/config.json`（`mcp.servers`, `type: "streamable-http"`） | `~/.zcode/AGENTS.md`、`.zcode/skills/` |
| **字节 Trae** | — | `.trae/mcp.json`（`mcpServers.<id>.url`） | `.trae/rules/`、`.trae/skills/` |
| **阿里 Qoder** | `.qoder-plugin/plugin.json` | `.qoder/mcp.json`（`mcpServers.<id>.url`） | `.qoder/rules/`、`.qoder/skills/` |
| **阿里 Qwen Code CLI** | `qwen-extension.json` | `~/.qwen/settings.json`（`mcpServers.<id>.httpUrl`） | `rules/AGENTS.md`、`.qwen/skills/` |
| **腾讯 CodeBuddy** | — | `.codebuddy/mcp.json`（`type: "http", url`） | `.codebuddy/rules/`、`.codebuddy/skills/` |
| **月之暗面 Kimi Code CLI** | — | `~/.kimi-code/mcp.json`（`type: "http", url`） | `.agents/skills/` |
| **百度 Comate（文心快码）** | — | `.comate/mcp.json`（`type: "http", url`） | `.comate/rules/`、`AGENTS.md` |

### 其他 IDE 与终端工具（8 个 + Open Agent Skills）

| 平台 | 插件清单 | MCP 配置差异 | 规则与技能路径 |
| --- | --- | --- | --- |
| **Windsurf** | — | `~/.codeium/windsurf/mcp_config.json`（使用 `serverUrl`） | `.windsurf/rules/*.md`（`trigger:`）、`.windsurf/skills/` |
| **OpenCode** | — | `~/.config/opencode/opencode.json`（`mcp.servers`, `type: "remote"`） | `~/.config/opencode/skills/` |
| **Cline** | — | `~/.cline/data/settings/cline_mcp_settings.json`（`type: "streamableHttp"`） | `.clinerules/`、`.cline/skills/` |
| **Roo Code** | — | `.roo/mcp.json`（`type: "streamable-http"`） | `.roo/rules/`、`.roo/skills/` |
| **AWS Kiro** | `POWER.md`、`mcp.json` | `mcp.json`（按 `keywords` 触发加载） | `~/.kiro/powers/<plugin>/` |
| **OpenClaw** | `openclaw.plugin.json` | `openclaw.json`（`mcp.servers`, `transport: "streamable-http"`） | `~/.openclaw/plugins/<plugin>/` |
| **Zed** | — | `settings.json`（`context_servers`） | `AGENTS.md` |
| **Block Goose** | — | `config.yaml`（`extensions`, `type: streamable_http`, `uri`） | `AGENTS.md` |
| **JetBrains AI / Junie** | — | `.junie/mcp.json`（`mcpServers`） | `.junie/skills/` |
| **Open Agent Skills** | 根 `skills/<name>/SKILL.md` | 通过 `npx skills add ShuraArmor/zkdx-agent-plugins` 发现 | 校验脚本保证根副本与插件内 `SKILL.md` 一致 |

---

## 4. 仓库维护约定

- **同步校验**：修改插件版本、`SKILL.md` 或规则文件后运行 `npm test`，脚本会检查所有清单版本号、根级 Skill 副本一致性、平台配置模板格式以及密钥泄露。
- **按平台复制**：`install.ps1` 和 `install.sh` 安装到 Antigravity 时只复制白名单内的文件和目录，不会把 `.claude-plugin/`、`.zcode-plugin/` 或 `clients/` 写进 `~/.gemini/config/plugins/`。
- **自动探测**：`-Target auto`（或 `--target auto`）只为本机已存在的客户端目录或 CLI 执行安装，不会在未安装的平台上新建配置目录。
