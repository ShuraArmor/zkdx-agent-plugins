# 沌序科技 Docs Studio (`zkdx-docs-studio` · `v2.0.0-beta.5`)

> **Beta 预览版本提示**：当前发布为 `2.0.0-beta.5`（对应 Docs Studio MCP Server `v2.1`，含 22 个工具 + 2 项规范资源 + `strictDesignSystem` 硬性设计系统风格锁），一套单一真相源现已全面覆盖 **20+ 国内外主流智能体平台**，原生内置 **Claude Code / Codex / Cursor / GitHub Copilot 四大 Marketplace** 及 **Antigravity / ZCode / Qoder / Gemini CLI / Qwen Code / Kiro Power / OpenClaw** 原生插件清单。

官方 AI 智能体插件，将 [沌序科技开发者文档工作台（Docs Studio）](https://developers.sys-forge.com/studio/) 的远程 Streamable HTTP MCP、三层目录 MDX 协作 Skill、`confirmationToken` 单次防篡改二段确认护栏与带 `BETA` 徽章的光棱图标打包为统一插件。

## v2.0.0-beta.5 核心能力

- **OpenID 认证的 OIDC / OAuth 2.1 一键登录授权**：自动通过 RFC 9728 发现由 `oidc-provider` 驱动的 `/studio/oidc` 授权服务，支持 RFC 8414 / RFC 7591 动态注册、PKCE S256、Refresh 轮换与重放吊销；改密或账号停用时即时失效全部授权。
- **22 个 MCP 工具 + 2 项规范资源 + 硬性设计系统风格锁**：
  - **三层目录全量治理**：`docs_manage_hierarchy` 支持顶栏栏目、次级目录分组与页面移动/排序/元数据/状态的草稿与直发管理；`docs_save_draft` 与 `docs_publish_direct` 支持在 `newPages` 中用 `newSection` + `newGroupTitle` 一步完成「新建顶栏栏目 → 新建次级目录 → 新建页面」。
  - **硬性设计系统风格锁**：`docs_validate`、草稿保存与线上构建三端统一拦截原生布局 HTML 标签（`<div>`/`<span>`/`<table>` 等）及 `style`/`className`，仅放行标准 Markdown + 全部 **10 套官方 MDX 原语** + **16 个官方架构图**。
  - **文档检索、历史、媒体、反馈与审计**：`docs_list_pages`、`docs_search`、`docs_read_page`、`docs_page_history`、`media_list`、`feedback_manage`、`audit_list`。
  - **管理员高危二段防篡改保护**：`docs_publish_direct`、`docs_delete_page`、`docs_manage_hierarchy(mode="publish")`、`reviews_decide_request(approve)`、`releases_manage(rollback)`、`portal_settings(update)` 均强制要求服务端 5 分钟单次 `confirmationToken`。
- **20+ 国内外主流智能体平台原生适配**：覆盖 Antigravity、Claude Code、OpenAI Codex、Cursor、VS Code / GitHub Copilot、Gemini CLI、智谱 ZCode、字节 Trae、阿里 Qoder & Qwen Code、腾讯 CodeBuddy、月之暗面 Kimi Code、百度 Comate、Windsurf、OpenCode、Cline/Roo、AWS Kiro Power、OpenClaw、Zed、Block Goose、JetBrains Junie 及 `npx skills add` 开放标准生态。

## 包含组件

| 类型 | 名称 | 说明 |
| --- | --- | --- |
| Remote MCP | `api`（Antigravity）/ `zkdx-docs-studio`（其余 20+ 平台） | 指向 `https://developers.sys-forge.com/studio/api/mcp` 的 22 个工具 + 2 项资源 |
| Skill | `docs-studio-authoring`（Claude Code 斜杠命令 `/zkdx-docs-studio:docs-studio-authoring`） | 三层目录 CRUD、10 套 MDX 原语 + 16 架构图规范与 `confirmationToken` 二段确认工作流 |
| Rules | `rules/AGENTS.md` + `.cursor/rules/*.mdc` + `.windsurf/rules/*.md` + `.zcode/rules.md` + `POWER.md` | 始终生效的防冲突哈希、MDX 风格锁、Schema 约束及高危防篡改护栏 |
| Brand Asset | `assets/logo.svg` + `assets/logo.png`（512×512） | 沌序科技曜黑光棱 + `BETA` 徽标（兼顾矢量与 Codex/ChatGPT PNG 规范） |

## 快速安装

### 1. Claude Code（支持 2.1.275+ 一步安装）

```bash
# 在 Claude Code 会话内一步安装：
/plugin install zkdx-docs-studio --marketplace ShuraArmor/zkdx-agent-plugins

# 或通过 CLI 命令行安装：
claude plugin marketplace add ShuraArmor/zkdx-agent-plugins
claude plugin install zkdx-docs-studio@zkdx-agent-plugins
```

### 2. OpenAI Codex（原生插件 + 集市）

```bash
codex plugin marketplace add ShuraArmor/zkdx-agent-plugins
codex plugin add zkdx-docs-studio@zkdx-agent-plugins
codex mcp login zkdx-docs-studio
```

### 3. 自动探测本机已装平台一键安装（支持全部 20+ 平台）

```powershell
# Windows PowerShell（自动扫描本机已安装的 Antigravity/Claude/Codex/Cursor/ZCode/Trae/Qoder/OpenCode 等）
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target auto

# 或指定任意单个平台：
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target zcode
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target windsurf
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target opencode
```

```bash
# macOS / Linux
./scripts/install.sh --target auto

# Open Agent Skills 通用安装（兼容 40+ 工具）
npx skills add ShuraArmor/zkdx-agent-plugins
```
