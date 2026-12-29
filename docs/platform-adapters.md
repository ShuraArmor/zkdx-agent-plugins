# 多平台 AI 智能体插件适配架构指南（20+ 主流平台）

本文档说明 `zkdx-agent-plugins` 如何用**一套核心内容**（同一套 Remote MCP 服务端、同一份业务 Skill、同一份安全护栏规则、同一套光棱 Logo）零冗余同时适配 **20+ 国内外主流 AI 智能体平台**与 **4 大原生 Marketplace**，并解释 Antigravity 等宿主平台的插件管理界面是如何生成的。

---

## 1. Antigravity 的「插件管理界面」是如何做出来的？

插件包里没有任何前端页面代码——宿主客户端根据声明式清单自动渲染整个详情页：

| 界面区域 | 数据来源 | 说明 |
| --- | --- | --- |
| 图标、名称、版本、简介、主页链接 | `plugin.json` | 仅允许官方白名单顶层字段（`name` / `displayName` / `version` / `description` / `logo` / `author` / `homepage` / `repository` / `license` / `keywords` / `skills` / `suggestedPrompts` / `disabled` / `extensions`）；未知字段会被静默丢弃 |
| 推荐快捷提问卡片 | `plugin.json` → `suggestedPrompts` | 最多 3 条，渲染在插件卡片与详情页 |
| 启用 / 停用 / 卸载开关 | 宿主内置 | 由 Language Server 统一写入受保护状态，修改后热生效 |
| **登录授权 / 账号连接区（Sign in / Connect）** | 两种机制 | 通用开放标准是 **Remote MCP + OAuth 2.1（OIDC）**；Gmail 等少数官方插件走第一方私有 CLI 机制 |
| 提供的能力清单（Skills / Rules / MCP Tools） | `skills/`、`rules/AGENTS.md`、`mcp_config.json` | 自动扫描并按 `<plugin_dir>_<server_key>` 命名空间隔离 |

---

## 2. 跨平台鉴权与安全护栏机制

1. **标准开放鉴权（全平台统一）**：
   - 服务端点 `https://developers.sys-forge.com/studio/api/mcp` 实现 RFC 9728（受保护资源元数据）、RFC 8414（授权服务器元数据）与 RFC 7591（动态客户端注册），底层由 OpenID Foundation 认证库 **`oidc-provider`** 驱动。
   - **Antigravity、Claude Code、OpenAI Codex、Cursor、VS Code Copilot、Gemini CLI、智谱 ZCode、Windsurf、OpenCode、Zed、Block Goose** 均在连接后自动弹出浏览器完成 OAuth 2.1 + PKCE S256 授权。
   - 对于部分暂未拦截 OAuth 弹窗的客户端旧版本（如部分版本 Trae / Comate），可在 Docs Studio 个人中心签发备用 PAT（`zkdx_pat_*`）通过本地环境变量注入 `Authorization: Bearer ...`（严禁明文提交进仓库）。
2. **`confirmationToken` 高危操作二段防篡改保护**：
   - 服务端对 6 项高危变更操作强制要求首次 `confirm: false` 预检并签发 5 分钟单次令牌 `confirmationToken`（绑定 `userId` + 参数 SHA-256 摘要）。
   - `rules/AGENTS.md`、`.cursor/rules/docs-studio.mdc`、`.windsurf/rules/docs-studio.md`、`.zcode/rules.md`、`POWER.md` 及 `skills/docs-studio-authoring/SKILL.md` 均受 `validate-plugins.mjs` 强一致校验保护。

---

## 3. 20+ 主流智能体平台完整适配对照表

### 一、四大原生集市（Marketplace）+ 六大海外主力
| 平台 | 插件 / 扩展清单 | 集市目录（仓库根） | MCP 传输配置键 | 规则与技能 |
| --- | --- | --- | --- | --- |
| **Antigravity** | `plugin.json` | 官方 Marketplace / 本地目录 | `mcp_config.json`（`mcpServers.api.url`） | `rules/AGENTS.md` + `skills/` |
| **Claude Code 2.1+** | `.claude-plugin/plugin.json` | `.claude-plugin/marketplace.json` | `.mcp.json`（`type: "http", url`） | `rules/AGENTS.md` + `skills/` |
| **OpenAI Codex 0.157+** | `.codex-plugin/plugin.json` | `.agents/plugins/marketplace.json` | `.mcp.json` / `clients/codex-config.toml` | `skills/` + `agents/openai.yaml` |
| **Cursor** | `.cursor-plugin/plugin.json` | `.cursor-plugin/marketplace.json` | `.mcp.json` / `~/.cursor/mcp.json` | `.cursor/rules/*.mdc` + `.cursor/skills/` |
| **VS Code / Copilot** | `plugin.json` + `mcp.json` | `.github/plugin/marketplace.json` | `mcp.json`（`type: "streamable-http"`）/ `.vscode/mcp.json`（`servers`） | `skills/` |
| **Gemini CLI** | `gemini-extension.json` | Git 扩展源 | 内联 `mcpServers.<id>.httpUrl` | `contextFileName: "rules/AGENTS.md"` + `skills` |

### 二、国内主流大厂 AI 智能体平台（7 大主力）
| 平台 | 插件 / 扩展清单 | MCP 配置文件与键 | 规则与技能路径 |
| --- | --- | --- | --- |
| **智谱 ZCode** | `.zcode-plugin/plugin.json` | `.mcp.json` / `~/.zcode/cli/setting.json`（`type: "streamable-http"`） | `.zcode/rules.md` + `.zcode/skills/` |
| **字节 Trae** | — | `.trae/mcp.json`（`mcpServers.<id>.url`） | `.trae/rules/` + `.trae/skills/` |
| **阿里 Qoder** | `.qoder-plugin/plugin.json` | `.qoder/mcp.json`（`mcpServers.<id>.url`） | `.qoder/rules/` + `.qoder/skills/` |
| **阿里 Qwen Code CLI** | `qwen-extension.json` | `~/.qwen/settings.json`（`mcpServers.<id>.httpUrl`） | `rules/AGENTS.md` + `.qwen/skills/` |
| **腾讯 CodeBuddy** | — | `.codebuddy/mcp.json`（`type: "http", url`） | `.codebuddy/rules/` + `.codebuddy/skills/` |
| **月之暗面 Kimi Code CLI** | — | `~/.kimi-code/mcp.json`（`type: "http", url`） | `.agents/skills/`（原生共享） |
| **百度 Comate（文心快码）** | — | `.comate/mcp.json`（`type: "http", url`） | `.comate/rules/` + `AGENTS.md` |

### 三、全球主流 IDE / 开源终端 / 个人 Agent（7+ 平台）
| 平台 | 插件清单 | MCP 配置与关键字段差异 | 规则与技能路径 |
| --- | --- | --- | --- |
| **Windsurf** | — | `~/.codeium/windsurf/mcp_config.json`（**`serverUrl`**，原生 OAuth） | `.windsurf/rules/*.md`（`trigger:`）+ `.windsurf/skills/` |
| **OpenCode** | — | `~/.config/opencode/opencode.json`（**`mcp.servers`**, `type: "remote"`） | `~/.config/opencode/skills/` |
| **Cline** | — | `~/.cline/data/settings/cline_mcp_settings.json`（**`type: "streamableHttp"`**） | `.clinerules/` + `.cline/skills/` |
| **Roo Code（兼容）** | — | `.roo/mcp.json`（**`type: "streamable-http"`**） | `.roo/rules/` + `.roo/skills/` |
| **AWS Kiro** | `POWER.md` + `mcp.json` | `mcp.json`（按 `keywords` 动态激活防上下文膨胀） | `~/.kiro/powers/<plugin>/` |
| **OpenClaw** | `openclaw.plugin.json` | `openclaw.json`（**`mcp.servers`**，`transport: "streamable-http"`） | `~/.openclaw/plugins/<plugin>/` |
| **Zed** | — | `settings.json`（**`context_servers`**，原生 OAuth 按钮） | `AGENTS.md` |
| **Block Goose** | — | `config.yaml`（**`extensions`**, `type: streamable_http`, **`uri`**） | `AGENTS.md` |
| **JetBrains AI / Junie** | — | `.junie/mcp.json`（`mcpServers`） | `.junie/skills/` |
| **Open Agent Skills (40+ 工具)** | 根 `skills/<name>/SKILL.md` | 通过 `npx skills add ShuraArmor/zkdx-agent-plugins` 自动发现 | CI 保证根镜像与插件 Skill 字节级一致 |

---

## 4. 单一真相源（Single Source of Truth）与隔离原则

- **业务资产不复制**：核心 MCP 端点、工作流 `SKILL.md`、护栏 `rules/AGENTS.md` 与品牌 Logo 集中维护；根 `skills/` 镜像及平台规则副本全部由 `scripts/validate-plugins.mjs` 做自动化防漂移校验。
- **安装器按平台精确裁剪**：`install.ps1` / `install.sh` 对 Antigravity 仅 staging 白名单目录，绝不把 `.claude-plugin/`、`.zcode-plugin/`、`clients/` 等无关文件污染到 `~/.gemini/config/plugins/`。
- **`auto` 自动探测模式**：`-Target auto` 仅检测本机实际已安装的 CLI 或配置目录并执行安装，不在干净机器上制造多余目录。
