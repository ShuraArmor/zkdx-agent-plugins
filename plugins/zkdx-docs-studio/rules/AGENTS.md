# 沌序科技 Docs Studio MCP 使用护栏

调用 Docs Studio 远程 MCP（`https://developers.sys-forge.com/studio/api/mcp`）操作开发者文档时，必须遵守以下规则：

1. **编辑前先读取并保留防冲突哈希**：修改任何文档前，必须先调用 `docs_read_page` 获取最新正文与 `contentHash`，并在写入时传入 `baseFileHashes`，避免静默覆盖同事刚刚发布的修改。
2. **提交前必须校验 MDX 安全性**：调用 `docs_save_draft` 或 `docs_publish_direct` 前，先用 `docs_validate` 验证 MDX 语法与已注册组件，严禁写入未注册 JSX 组件、`import`/`export` 语句或真实 API Key/密钥。
3. **高危操作必须执行二次确认**：当 `docs_publish_direct`、`docs_delete_page`、`reviews_decide_request(decision="approve")`、`releases_manage(action="rollback")` 或 `portal_settings(action="update")` 返回 `requiresConfirmation: true` 与 `riskWarnings` 时，**严禁擅自补传 `confirm: true`**——必须先把影响范围、Diff 摘要与风险提醒清楚展示给用户，收到用户明确同意后再传 `confirm: true` 执行。
4. **角色权限边界**：如果 `studio_whoami` 返回角色为 `editor`，不要尝试直发、删页或回滚，直接走 `docs_save_draft` → `docs_submit_request` 提交审核队列。
