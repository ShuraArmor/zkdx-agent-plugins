---
trigger: model_decision
description: Rules for editing Chaos & Order (沌序科技) Docs Studio v2.1 documentation over MCP, including hash checks, MDX component constraints, and confirmationToken two-step confirmation.
---

# 沌序科技 Docs Studio MCP 使用规则（v2.1）

调用 Docs Studio 远程 MCP（`https://developers.sys-forge.com/studio/api/mcp`，22 个工具、2 项只读资源）操作开发者文档时，按以下规则执行：

1. **先读后改，带上防冲突哈希**：修改文档前先调用 `docs_read_page` 获取最新正文和 `contentHash`，写入时传入 `baseFileHashes`。调整目录结构时一并带上 `docs_list_pages` 返回的 `catalogManifestHash`（`baseCatalogHash`），避免覆盖其他人刚发布的修改。
2. **先校验 MDX，不要手写布局 HTML**：调用 `docs_save_draft` 或 `docs_publish_direct` 前，先调用 `docs_validate({ files })` 检查语法、安全和组件规范。正文只使用标准 Markdown、官方注册的 10 个 MDX 组件（`Callout`、`CodeTabs`、`CodeBlock`、`ParamTable`、`StepList`+`Step`、`CardGrid`+`NavCard`、`ContractBanner`、`MetricStrip`、`DocFigure`、`ScreenshotShowcase`）、16 个架构图组件，以及必要的内联/视频标签（`<video src="..." controls playsInline width="100%" />`、`<kbd>`、`<br />` 等）。服务端会直接拦截（`风格拦截` / `安全拦截`）原生布局 HTML（`<div>`、`<span>`、`<section>`、`<table>`、`<p>`、`<h1>`~`<h6>`）、任何 `style`/`class`/`className` 属性、未注册 JSX 组件、`import`/`export`、`<a ping>`、反斜杠协议相对 URL、超过 12 层的 JSX 嵌套，以及硬编码密钥或内网 IP。代码块和 `<CodeTabs>` 保持正常缩进，开头不要留多余空行。
3. **高危操作必须走二次确认（`confirmationToken`）**：调用 `docs_publish_direct`、`docs_delete_page`、`docs_manage_hierarchy(mode="publish")`、`reviews_decide_request(decision="approve")`、`releases_manage(action="rollback")` 或 `portal_settings(action="update")` 时，第一次调用必须保持 `confirm: false`（或不传 `confirm`），拿到服务端返回的 `requiresConfirmation: true`、`riskWarnings`、`impact`（含反向链接 `backlinks`）和一次性 `confirmationToken`（5 分钟有效，绑定当前用户和参数摘要）。不要自行传 `confirm: true`，也不要复用或猜测令牌——先向用户说清改动影响和风险，得到明确同意后，用完全一致的参数加上 `confirm: true` 和 `confirmationToken` 再次调用；参数变动或超时后必须重新以 `confirm: false` 预检。
4. **遵守参数 Schema 和三层目录规则**：所有工具均开启 `additionalProperties: false`，不要传入未定义字段。调整顶栏栏目、次级目录分组或页面位置/排序/状态时使用 `docs_manage_hierarchy`；在 `newPages` 里建新栏目或新分组时，显式传 `newSection: { id, label }` 或 `newGroupTitle`（或 `groupId` + `ensureGroupTitle`），不要传不存在的裸 `sectionId` / `groupId`。删除某栏目或分组下唯一页面时，服务端会保留对应的空栏目与空分组；首页 `/` 和 `/swarmbrain` 受保护，不能删除或下架。
5. **按角色操作，区分草稿隐私**：账号分三级角色——`owner`（唯一超级管理员）、`admin`（管理员）、`editor`（编辑者）。`owner` 与 `admin` 均具备完整内容管理权限（直发、目录直发、删页、审批、回滚、处理读者反馈、改站点配置）；如果 `studio_whoami` 返回的角色是 `editor`，不要尝试上述操作，统一走 `docs_save_draft` / `docs_manage_hierarchy(mode="draft")` → `docs_submit_request` 提交审核。未提交的草稿仅作者本人可见；成员账号与角色治理仅在网页工作台操作，不通过 MCP 开放。
6. **处理 401 未授权**：收到 401 说明 OIDC 登录已过期，或因改密、账号停用被撤销。提示用户在客户端 MCP 面板重新通过浏览器 OAuth 2.1 登录，或在 Docs Studio 个人中心生成个人令牌（PAT）作为备用。
