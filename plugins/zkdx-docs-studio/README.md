# 沌序科技 Docs Studio (`zkdx-docs-studio` · `v2.0.0-beta.3`)

> **Beta 预览版本提示**：当前发布为 `2.0.0-beta.3`（对应 Docs Studio MCP Server `v2.1`，含 22 个工具 + 2 项资源 + `strictDesignSystem` 硬性设计系统风格锁），核心 OIDC 鉴权、三层目录全量 CRUD 与 `confirmationToken` 防篡改护栏已上线。正式生产变更请优先走草稿提审或严格二段确认闭环。

官方 AI 智能体插件，将 [沌序科技开发者文档工作台（Docs Studio）](https://developers.sys-forge.com/studio/) 的远程 Streamable HTTP MCP、三层目录 MDX 协作 Skill、`confirmationToken` 单次防篡改二段确认护栏与带 `BETA` 徽章的光棱矢量图标打包为统一插件，一套源码同时适配 **Antigravity、Claude Code、Cursor、Gemini CLI、OpenAI Codex CLI 与 VS Code Copilot**。

## v2.0.0-beta.2 核心能力

- **OpenID 认证的 OIDC / OAuth 2.1 一键登录授权**：自动通过 RFC 9728 发现由 `oidc-provider` 驱动的 `/studio/oidc` 授权服务，支持 RFC 8414 / RFC 7591 动态注册、PKCE S256、Refresh 轮换与重放吊销；改密或账号停用时即时失效全部授权。
- **22 个 MCP 工具 + 2 项规范资源（完整覆盖 Web 工作台能力）**：
  - **三层目录全量治理**：`docs_manage_hierarchy` 支持顶栏栏目、次级目录分组与页面移动/排序/元数据/状态的草稿与直发管理；`docs_save_draft` 与 `docs_publish_direct` 支持在 `newPages` 中用 `newSection` + `newGroupTitle` 一步完成「新建顶栏栏目 → 新建次级目录 → 新建页面」。
  - **文档检索、历史与体检**：`docs_list_pages`、`docs_search`、`docs_read_page`、`docs_page_history`（Git 提交历史与历史版本 Diff）、`docs_validate`（草稿预检与全站体检双模式）。
  - **草稿提审与清理**：`docs_save_draft`、`docs_list_requests`、`docs_get_request`、`docs_submit_request`、`docs_withdraw_request`、`docs_delete_request`。
  - **媒体、反馈与审计**：`media_list`、`feedback_manage`（查询与管理员状态处置）、`audit_list`（审计日志分页查询）。
  - **管理员高危二段防篡改保护**：`docs_publish_direct`、`docs_delete_page`（删孤页保留空栏目/分组 + 扫描反向死链）、`docs_manage_hierarchy(mode="publish")`、`reviews_decide_request(approve)`、`releases_manage(rollback)`、`portal_settings(update)` 均强制要求服务端 5 分钟单次 `confirmationToken`。

## 包含组件

| 类型 | 名称 | 说明 |
| --- | --- | --- |
| Remote MCP | `api`（Antigravity 命名空间 `zkdx-docs-studio_api`）/ `zkdx-docs-studio` | 指向 `https://developers.sys-forge.com/studio/api/mcp` 的 22 个工具 + 2 项资源 |
| Skill | `docs-studio-authoring` | 三层目录 CRUD、一步建栏建页、双模式 MDX 体检、历史/媒体/反馈/审计与 `confirmationToken` 二段确认工作流 |
| Rule | `rules/AGENTS.md`（及 Cursor `.mdc`） | 始终生效的防冲突哈希、MDX 安全与代码缩进规范、Schema 约束及高危防篡改护栏 |
| Brand Asset | `assets/logo.svg` | 沌序科技曜黑光棱 + 纯矢量 `BETA` 徽标（明暗双主题与多尺寸高对比适配） |

## 快速安装与卸载

```powershell
# Windows PowerShell — 安装到 Antigravity（推荐）
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target antigravity

# 卸载 Antigravity 本地插件
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target antigravity -Uninstall

# 安装到其他平台（claude / cursor / gemini / codex / vscode）
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target cursor
```

```bash
# macOS / Linux
./scripts/install.sh --target antigravity
./scripts/install.sh --target antigravity --uninstall
```
