---
name: docs-studio-authoring
description: >-
  Read, search, edit, organize, validate, review, publish, or roll back Chaos &
  Order (沌序科技) developer documentation on Docs Studio v2.1 through its remote
  MCP server (22 tools and 2 read-only resources). Covers OAuth 2.1 (OIDC)
  sign-in, 3-layer catalog hierarchy edits, MDX component validation,
  conflict-safe drafts, and single-use confirmationToken approval for
  production changes.
---

# 沌序科技 Docs Studio v2.1 文档编辑与发布流程

本技能通过 Docs Studio 远程 Streamable HTTP MCP（`https://developers.sys-forge.com/studio/api/mcp`，协议版本 `2025-11-25` ~ `2024-11-05`，提供 22 个工具和 2 项只读资源），处理开发者文档的检索、目录调整、MDX 编写、历史对比、媒体与反馈查询、草稿提审以及审核发布。

## 1. 连接检查与参考资源

1. 开始前先调用 `studio_whoami`，确认当前登录账号、角色（`owner` 唯一超级管理员 / `admin` 管理员 / `editor` 编辑者）、认证方式（`oauth` 或 `pat`）和线上版本号（`liveRelease`）。其中 `owner` 与 `admin` 在文档与站点管理上权限一致（`permissions.directPublish === true`）；成员与角色治理（如授予/撤销管理员）仅在网页工作台完成，不通过 MCP 开放。
2. 若返回 `401 Unauthorized`：服务端通过 `oidc-provider`（发行方 `/studio/oidc`）提供浏览器 OAuth 2.1 + PKCE S256 登录，改密或停用账号后会立即吊销已有授权。请提示用户在插件管理页「账号」标签页退出并重新登录，或前往 Docs Studio 右上角头像 → **个人中心 → MCP 接入与令牌** 生成个人令牌（`zkdx_pat_*`）。
3. 需要确认组件语法或当前站点目录时，调用 `docs_get_authoring_guide` 或读取以下只读资源：
   - `docs://authoring-guide` — 合法 MDX 组件写法、拦截规则与当前站点栏目/分组列表
   - `docs://manifest` — 当前站点 `manifest.json` 的目录与发布状态

## 2. 三层目录与新建页面

文档按三层组织：**顶栏栏目（`sectionId`）→ 次级目录分组（`groupId`）→ 文档页面（`path` / `contentFile`）**，页面顶部面包屑按此结构自动生成。

- 调用 `docs_list_pages` 读取完整的 `sections` 树（含 `id`、`label`、`indexPath`、`totalPages`、`groups: [{ id, title, indexPath, pages }]`）、`catalogManifestHash` 以及每页所属 `groupId`。
- **方式 A：新建页面时顺带创建新栏目或分组**（在 `docs_save_draft` 或 `docs_publish_direct` 的 `newPages` 中传参）：
  - 必填：`title`、`slug`、`content`，以及现有 `sectionId` 或 `newSection` 二选一
  - 新建顶栏栏目：传 `newSection: { id: "blog", label: "博客" }`（同批次多页可传 `sectionId: "blog", ensureSectionLabel: "博客"`）
  - 新建次级分组：传 `newGroupTitle: "公司规范"`（自动生成分组 ID），或同时传 `groupId: "blog-company-rules", ensureGroupTitle: "公司规范"` 指定 ID 和标题
  - 可选：`shortTitle`、`path`、`contentFile`、`summary`、`keywords`、`status`（`published` / `draft` / `hidden`）
  - 不要传入不存在的裸 `sectionId` 或 `groupId`，服务端会直接报错拒绝。
- **方式 B：用 `docs_manage_hierarchy` 批量调整目录**（单次最多 20 项操作）：
  - 顶栏栏目：`add_section`、`rename_section`、`reorder_section`、`set_section_index`、`delete_section`（仅限空栏目）
  - 次级分组：`add_group`、`rename_group`、`reorder_group`、`delete_group`（仅限空分组）
  - 页面组织与元数据：`rename_page`、`move_page`、`reorder_page`、`update_page_meta`（改标题、摘要、关键词或 `status`）
  - `mode: "draft"` 所有角色可用，传 `requestId` 可合并进已有草稿并保留已有正文修改；`mode: "publish"` 仅 `owner` / `admin` 可用，须经过 `confirmationToken` 二次确认。
- 删除某栏目或分组下唯一页面时，服务端会保留对应的空栏目与空分组，不会连带清空目录。首页 `/` 与 `/swarmbrain` 受系统保护，不可删除或下架。

## 3. 日常编辑、校验与提审（所有角色）

1. **查找文档与素材**：用 `docs_list_pages` 或 `docs_search({ query, limit })` 定位页面；引用现有图片或视频前先调 `media_list` 获取真实 `/media/...` 地址。
2. **读取正文与哈希**：调 `docs_read_page({ path }` 或 `{ file })` 获取最新正文和 `contentHash`；需要对比历史版本时调 `docs_page_history(action="list" | "read")`。
3. **校验**：
   - 检查单次修改：`docs_validate({ files: { [file]: nextContent } })`
   - 检查全站问题（断链、未注册组件、缺失媒体、SEO）：不传 `files` 调用 `docs_validate({})`
4. **保存与提审**：
   - `docs_save_draft`：新建或传 `requestId` 更新私有草稿，务必带上 `baseFileHashes: { [file]: contentHash }` 防止覆盖并发改动。
   - `docs_list_requests` / `docs_get_request`：查看变更单列表和逐文件 Diff。
   - `docs_submit_request` / `docs_withdraw_request` / `docs_delete_request`：提交审核、撤回待审单或删除作废草稿。

## 4. 媒体库、读者反馈与审计日志

- `media_list`：按 `query`、`source`、`kind`、`unusedOnly` 检索媒体文件，并查看哪些文档引用了该素材。
- `feedback_manage`：`action="list"` 查看读者评价与反馈；`owner` / `admin` 可通过 `action="update"` 修改状态（`open` / `in_progress` / `resolved` / `dismissed`）并填写 `adminNote`。
- `audit_list`：分页查看操作记录（`owner` / `admin` 可按成员、动作、关键词筛选全团队，`editor` 只看到自己的记录）。

## 5. MDX 组件与样式约束

服务端校验、编辑器预览与线上构建均开启 `strictDesignSystem`：
- **禁止原生布局 HTML 与自定义样式**：手写 `<div>`、`<span>`、`<section>`、`<table>`、`<h1>`~`<h6>`、`<p>` 等布局标签，或在任意标签上写 `style`、`class`、`className`，都会触发服务端 `风格拦截`。
- **禁止不安全语法**：未注册 JSX、`import`/`export`、内联 JS 表达式、`<a ping>`、反斜杠协议相对 URL、超过 12 层的 JSX 嵌套，以及真实密钥或内网 IP。
- **10 个已注册 MDX 组件**（按需选用）：
  1. `<Callout type="info|tip|warn|warning|danger|failclosed" title="标题">正文内容</Callout>` — 提示/警示框
  2. `<CodeTabs tabs={[{ label: "Python", language: "python", code: \`...\` }, { label: "Node.js", language: "ts", code: \`...\` }]} />` — 多语言代码切换
  3. `<CodeBlock language="python" title="example.py" code={\`...\`} />` — 单语言代码块（常规情况直接用三反引号 Markdown 代码块即可）
  4. `<ParamTable title="参数说明" filterable={true} params={[{ name: "...", type: "...", required: true, defaultVal: "...", description: "..." }]} />` — 参数表
  5. `<StepList><Step number={1} title="步骤标题">说明</Step><Step number={2} title="下一步">说明</Step></StepList>` — 步骤条
  6. `<CardGrid cols={2}><NavCard to="/..." icon="quickstart|build|architecture|reference|terminal|robotics" code="OPTIONAL" title="标题" description="简介" /></CardGrid>` — 导航卡片网格
  7. `<ContractBanner status="Stable Public Contract" version="v1.0.0" importPath="@zkdx/swarmbrain" summary="契约说明" />` — 版本/契约横幅
  8. `<MetricStrip items={[{ value: "99.9%", label: "可用性", sub: "SLA" }, { value: "<1s", label: "版本回滚", sub: "软链切换" }]} />` — 指标条
  9. `<DocFigure src="/media/studio/xxx.png" alt="描述" caption="图注" />` — 支持点击放大的配图
  10. `<ScreenshotShowcase slides={[{ label: "视角一", src: "/screenshots/a.png", alt: "标题", caption: "说明", highlights: ["要点 1"] }]} />` — 多图切换展示
- **16 个架构图组件**（如 `<ThreeLayerArchitectureDiagram />`、`<SafetyLadderInteractive />` 等）：通过 `docs_get_authoring_guide` 或 `docs://authoring-guide` 查看最新名称清单。
- **允许的内联与视频标签**：`<video src="/media/studio/xxx.mp4" controls playsInline width="100%" />`、`<kbd>`、`<br />`、`<sub>`/`<sup>`、`<details>`/`<summary>`（同样不能带 `style`/`className`）。
- 代码块和 `<CodeTabs>` 保持规范缩进，代码开头不要留空行。

## 6. 超管 / 管理员高危操作与二次确认（`confirmationToken`）

仅当 `studio_whoami` 返回 `role` 为 `owner` 或 `admin`（即 `permissions.directPublish === true`）时，才可调用以下 6 个会影响线上站点的操作（`reviews_decide_request` 的 `reject` 分支无需二次确认，但需要填写 `comment`）：

- `docs_publish_direct` — 跳过审核直接构建并发布到线上（支持在 `newPages` 中顺带建新栏目/分组）
- `docs_delete_page` — 删除页面并重新构建线上站点（预检会列出受影响的反向链接 `backlinks`，保留空栏目与空分组）
- `docs_manage_hierarchy`（`mode: "publish"`）— 直接将目录结构调整发布到线上
- `reviews_decide_request`（`decision: "approve"`）— 批准变更单并构建上线
- `releases_manage`（`action: "rollback"`）— 回滚到指定历史版本（查看版本列表用 `action: "list"`）
- `portal_settings`（`action: "update"`）— 修改站点名称、首页标题、顶栏外链或语言切换开关（读取用 `action: "get"`）

**二次确认步骤（服务端强制执行）**：
1. **预检**：首次调用保持 `confirm: false`（或不传 `confirm`），读取服务端返回的 `requiresConfirmation: true`、`riskWarnings`、`impact` 以及一次性 `confirmationToken`（`zkdx_cfm_*`，5 分钟有效，绑定当前用户和参数 SHA-256 摘要）。
2. **向用户确认**：把受影响的页面链接、反向断链和风险提示清楚告知用户，不要擅自传 `confirm: true`。
3. **带令牌执行**：用户明确同意后，使用完全一致的参数加上 `confirm: true` 和 `confirmationToken` 再次调用。若参数有修改或超过 5 分钟，必须重新预检。
4. **反馈结果**：告知用户新版本号（`release.version`）、生效页面链接，以及如需撤销可参考的回滚方式（`riskNotice.rollbackHint`）。

## 7. 常见错误处理

- **409 并发冲突**：重新调 `docs_read_page` 或 `docs_list_pages` 拉取最新正文和哈希，合并他人改动后再提交。
- **400 `confirmationToken` 无效**：令牌超时（超过 5 分钟）、已使用或两次调用参数不一致，重新执行 `confirm: false` 预检并请用户再次确认。
- **429 请求过频**：MCP 接口限流 180 次/分钟，按响应头 `Retry-After` 等待后重试，并尽量把多文件或多目录修改合并到单次调用中。
