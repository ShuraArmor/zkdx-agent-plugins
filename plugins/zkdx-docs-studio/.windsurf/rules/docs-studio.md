---
trigger: model_decision
description: Chaos & Order (沌序科技) Docs Studio v2.1 MCP (22 tools) editing, 3-layer hierarchy CRUD, MDX style-lock validation, and confirmationToken two-step high-risk guardrails.
---

# 沌序科技 Docs Studio MCP 使用护栏（v2.1）

调用 Docs Studio 远程 MCP（`https://developers.sys-forge.com/studio/api/mcp`，22 个工具 + 2 项资源）操作开发者文档时，必须严格遵守以下规则：

1. **编辑前先读取并保留防冲突哈希**：修改任何文档前，必须先调用 `docs_read_page` 获取最新正文与 `contentHash`，写入时传入 `baseFileHashes`；调整目录结构时推荐携带 `docs_list_pages` 返回的 `catalogManifestHash`（`baseCatalogHash`），避免静默覆盖同事刚刚发布的修改。
2. **严格遵守设计系统风格锁与 MDX 安全规范**：调用 `docs_save_draft` 或 `docs_publish_direct` 前，先用 `docs_validate({ files })` 验证 MDX 语法、安全性与风格锁。正文**只允许使用标准 Markdown 语法 + 官方注册的 10 套 MDX 原语（`Callout` / `CodeTabs` / `CodeBlock` / `ParamTable` / `StepList`+`Step` / `CardGrid`+`NavCard` / `ContractBanner` / `MetricStrip` / `DocFigure` / `ScreenshotShowcase`）+ 16 个官方架构图 + 必要内联/视频标签（`<video src="..." controls playsInline width="100%" />`、`<kbd>`、`<br />` 等）**。服务端已硬性拦截（`风格拦截` / `安全拦截`）：任何原生布局 HTML 标签（`<div>`、`<span>`、`<section>`、`<table>`、`<p>`、`<h1>`~`<h6>` 等）、任何 `style` / `class` / `className` 自定义样式属性、未注册 JSX 组件、`import`/`export`、`<a ping>`、反斜杠协议相对 URL、超深 JSX 嵌套（>12 层）或真实 API Key/密钥/内网 IP；代码块与 `<CodeTabs>` 须保持规范缩进且不在开头留无意义空行。
3. **高危操作必须执行 `confirmationToken` 单次防篡改二段确认**：调用 `docs_publish_direct`、`docs_delete_page`、`docs_manage_hierarchy(mode="publish")`、`reviews_decide_request(decision="approve")`、`releases_manage(action="rollback")` 或 `portal_settings(action="update")` 时，首次必须保持 `confirm: false`（或不传 `confirm`）获取服务端返回的 `requiresConfirmation: true`、`riskWarnings`、`impact`（含反向死链 `backlinks`）以及单次有效的 `confirmationToken`（5 分钟 TTL，绑定用户与参数 SHA-256 摘要）。**严禁擅自补传 `confirm: true` 或伪造/复用令牌**——必须先把影响范围与风险提醒清楚展示给用户，收到明确同意后，使用**完全一致的参数 + `confirm: true` + `confirmationToken`** 重新调用；若参数调整或超时，必须重新以 `confirm: false` 预检。
4. **严格遵守输入 Schema 与三层目录规范**：全部 MCP 工具启用严格校验（`additionalProperties: false`），严禁传入未定义字段；操作三层目录（顶栏栏目 / 次级目录分组 / 页面移动改名排序与状态）使用 `docs_manage_hierarchy`，或在 `newPages` 中显式传入 `newSection: { id, label }` / `newGroupTitle`（或 `groupId` + `ensureGroupTitle`）一步建栏建组——切勿传不存在的裸 `sectionId` / `groupId`。删除单页时服务端会自动保留所属的空自定义顶栏栏目与空目录分组；核心首页 `/` 与 `/swarmbrain` 受系统保护不可删除或下架。
5. **角色权限与隐私边界**：如果 `studio_whoami` 返回角色为 `editor`，不要尝试直发、目录直发、删页、审批上线、回滚、处理读者反馈状态或修改站点全局配置，直接走 `docs_save_draft` / `docs_manage_hierarchy(mode="draft")` → `docs_submit_request` 提交审核队列；未提交草稿严格私有，仅作者本人可见。
6. **401 鉴权失效处理**：若服务端返回 401，说明 OIDC 会话已过期或因修改密码/账号停用被即时吊销，请引导用户在插件管理页「账号」标签页退出并重新通过浏览器 OAuth 2.1（OIDC）登录授权，或在 Docs Studio 个人中心签发备用个人令牌（PAT）。
