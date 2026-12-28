---
name: docs-studio-authoring
description: >-
  Use whenever the user wants to read, search, edit, create, validate, review,
  publish, or roll back Chaos & Order (沌序科技) developer documentation on Docs
  Studio via its remote MCP server. Covers OAuth login authorization, MDX
  component conventions, conflict-safe draft submission, and mandatory two-step
  confirmation for high-risk admin actions.
---

# 沌序科技 Docs Studio · 文档协同与提审工作流

通过 Docs Studio 远程 MCP（`https://developers.sys-forge.com/studio/api/mcp`）协助用户完成开发者文档的阅读、编辑、自检、提审与管理员审发。

## 1. 首次连接与身份确认

1. 会话开始时先调用 `studio_whoami` 确认当前授权账号、角色（`admin` 或 `editor`）以及线上最新版本。
2. 如果工具返回未授权（401），提醒用户在插件管理页点击登录授权，或在个人中心生成备用个人令牌。
3. 编写复杂组件（`<CodeTabs>` / `<ParamTable>` / `<Callout>` / `<CardGrid>`）前，先调用 `docs_get_authoring_guide` 获取当前站点合法组件与栏目 ID（`sectionId`）。

## 2. 标准文档编辑与提审闭环（所有角色推荐）

1. **定位**：调用 `docs_list_pages` 或 `docs_search` 找到目标文档路径。
2. **读取**：调用 `docs_read_page` 读取最新正文，记录返回的 `file` 与 `contentHash`。
3. **预检**：编辑完成后，调用 `docs_validate({ files: { [file]: nextContent } })` 验证 MDX 语法与组件白名单无误。
4. **存草稿**：调用 `docs_save_draft`，传入清晰的 `title`、`files`（及可选 `newPages`）和 `baseFileHashes: { [file]: contentHash }`。
5. **提交审核**：向用户展示 `diffSummary`；若用户要求提交，则调用 `docs_submit_request({ requestId })` 推入管理员审核队列。

## 3. 管理员高危操作规范（二段确认铁律）

仅当 `studio_whoami` 显示 `role === "admin"` 时，方可调用以下生产变更工具：

- `docs_publish_direct`（跳过审核队列直接构建并切换公网）
- `docs_delete_page`（永久删除页面并重编公网；会扫描站内反向引用死链）
- `reviews_decide_request`（`decision: "approve"` 批准变更单上线）
- `releases_manage`（`action: "rollback"` 1 秒原子回滚线上版本）
- `portal_settings`（`action: "update"` 修改全站站点名与顶栏外链）

**严格流程**：
1. 首次调用时**不要传 `confirm: true`**，让服务端返回 `requiresConfirmation: true`、`riskWarnings` 与 `impact` 摘要。
2. 将变更范围、受影响公网 URL、反向死链（如有）和风险提示完整呈现给用户。
3. 仅在用户明确回复确认后，携带 `confirm: true` 重新调用，并在结果中告知新版本号及 1 秒回滚指引。

## 4. 并发冲突（409）处理

若写入或提审返回 409 冲突错误，说明线上文档在你读取之后已被其他同事更新：
1. 重新调用 `docs_read_page` 拉取最新版本与新的 `contentHash`。
2. 保留同事的线上修改，将本次改动安全合并后再保存或提交，严禁无视冲突强行覆盖。
