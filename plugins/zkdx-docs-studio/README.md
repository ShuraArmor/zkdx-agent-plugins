# 沌序科技 Docs Studio (`zkdx-docs-studio` · `v2.0.0-beta.6`)

> 当前为 Beta 版本（`2.0.0-beta.6`），对应 Docs Studio MCP Server `v2.1`（22 个工具、2 项只读资源）。

本插件将 [沌序科技 Docs Studio](https://developers.sys-forge.com/studio/) 的远程 Streamable HTTP MCP、文档写作 Skill、使用规则与图标打包在一起，支持在常用 AI 编程工具中直接连接并维护开发者文档。

## 主要功能

- **OAuth 2.1（OIDC）登录与三级权限继承**：通过 RFC 9728 / RFC 8414 / RFC 7591 自动发现 `/studio/oidc`（由 `oidc-provider` 提供），使用浏览器完成 PKCE S256 授权；修改密码、停用账号或被强制下线后会立即吊销已有授权。授权令牌直接继承账号角色边界：`owner`（唯一超级管理员）与 `admin`（管理员）可执行直发、审核、删页、回滚与站点配置，`editor`（编辑者）仅限草稿与提审，未提交草稿严格仅作者本人可见。
- **文档与三层目录操作**：
  - `docs_list_pages`、`docs_search`、`docs_read_page`、`docs_page_history`：查询目录树、全文搜索、读取正文与历史版本。
  - `docs_manage_hierarchy`：按草稿或发布模式管理顶栏栏目、次级目录分组与页面位置/排序/元数据。
  - `docs_save_draft`、`docs_publish_direct`：保存草稿或直接发布，支持在 `newPages` 中通过 `newSection` 和 `newGroupTitle` 顺带创建新栏目和分组。
- **MDX 格式与组件校验**：`docs_validate` 在保存草稿与构建发布前拦截原生布局 HTML 标签（如 `<div>`、`<span>`、`<table>`）及 `style`/`className`，仅放行标准 Markdown、10 个注册 MDX 组件和 16 个架构图组件。
- **媒体、反馈与审计**：提供 `media_list`、`feedback_manage` 和 `audit_list`。
- **高危操作二次确认**：`docs_publish_direct`、`docs_delete_page`、`docs_manage_hierarchy(mode="publish")`、`reviews_decide_request(approve)`、`releases_manage(rollback)` 和 `portal_settings(update)` 均需先以 `confirm: false` 预检，获取 5 分钟有效的一次性 `confirmationToken` 并经用户确认后再执行。

## 插件内容

| 类型 | 位置 / 名称 | 说明 |
| --- | --- | --- |
| Remote MCP | `api`（Antigravity）/ `zkdx-docs-studio`（其他平台） | 指向 `https://developers.sys-forge.com/studio/api/mcp` |
| Skill | `docs-studio-authoring`（Claude Code 命令 `/zkdx-docs-studio:docs-studio-authoring`） | 目录操作、MDX 组件规范与二次确认发布流程 |
| Rules | `rules/AGENTS.md`、`.cursor/rules/*.mdc`、`.windsurf/rules/*.md`、`.zcode/rules.md`、`POWER.md` | 哈希防覆盖、MDX 约束与权限边界规则 |
| Icons | `assets/logo.svg`、`assets/logo.png`（512×512） | 插件图标（同时提供 SVG 与 PNG） |

## 安装方式

> 以下命令直接从本 GitHub 仓库自建市场拉取安装，未提交也无需依赖官方应用商店审核。

### Claude Code

```bash
# 方式 1：在终端通过 CLI 单行安装（自动添加本仓库市场并安装）
claude plugin install zkdx-docs-studio --marketplace ShuraArmor/zkdx-agent-plugins

# 方式 2：在 Claude Code 交互会话内分两步安装
/plugin marketplace add ShuraArmor/zkdx-agent-plugins
/plugin install zkdx-docs-studio@zkdx-agent-plugins
```

### OpenAI Codex

```bash
codex plugin marketplace add ShuraArmor/zkdx-agent-plugins
codex plugin add zkdx-docs-studio@zkdx-agent-plugins
codex mcp login zkdx-docs-studio
```

### 智谱 ZCode

```bash
zcode plugins marketplace add ShuraArmor/zkdx-agent-plugins
zcode plugins install zkdx-docs-studio@zkdx-agent-plugins
```

### 通过安装脚本（自动识别本机已装平台）

```powershell
# Windows PowerShell
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target auto

# 指定单个平台
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target antigravity
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target zcode
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target opencode
```

```bash
# macOS / Linux
./scripts/install.sh --target auto

# Agent Skills 通用安装
npx skills add ShuraArmor/zkdx-agent-plugins
```
