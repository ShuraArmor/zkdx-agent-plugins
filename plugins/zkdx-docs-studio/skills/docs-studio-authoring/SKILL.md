---
name: docs-studio-authoring
description: >-
  Use whenever the user wants to read, search, edit, create, reorganize
  sections/sub-groups, inspect history/media/feedback/audit logs, validate,
  review, publish, or roll back Chaos & Order (沌序科技) developer documentation
  on Docs Studio v2.1 via its remote MCP server (22 tools + 2 resources). Covers
  OpenID-certified OAuth 2.1 (OIDC) authorization, full 3-layer hierarchy CRUD,
  one-step newSection/newGroupTitle page creation, strict MDX validation,
  conflict-safe draft submission, and mandatory single-use confirmationToken
  two-step confirmation for high-risk admin actions.
---

# 沌序科技 Docs Studio v2.1 · 文档协同与全量运维工作流

通过 Docs Studio 远程 Streamable HTTP MCP（`https://developers.sys-forge.com/studio/api/mcp`，协议版本 `2025-11-25` ~ `2024-11-05`，共 **22 个工具 + 2 项只读资源**）协助用户完成开发者文档的检索、三层目录治理、正文编写、历史回溯、媒体/反馈/审计查询、草稿提审与管理员审发。

## 1. 首次连接、身份确认与规范资源

1. 会话开始先调用 `studio_whoami`，确认当前授权账号、角色（`admin` / `editor`）、令牌类型（`oauth` 或 `pat`）与当前线上版本（`liveRelease`）。
2. 若返回 `401 Unauthorized`：后端使用 OpenID Foundation 认证的 `oidc-provider`（发行方 `/studio/oidc`），支持浏览器 OAuth 2.1 + PKCE S256 自动发现；改密或停用账号会即时吊销全部授权。请引导用户在插件管理页「账号」标签页退出并重新登录，或在工作台右上角头像 → **个人中心 → MCP 接入与令牌** 签发备用个人令牌（`zkdx_pat_*`）。
3. 编写复杂组件或查看最新站点结构前，可调用 `docs_get_authoring_guide` 或读取 MCP 资源：
   - `docs://authoring-guide` — 本站合法 MDX 组件语法、安全红线与实时三层栏目/次级分组结构
   - `docs://manifest` — 当前全站 `manifest.json` 完整目录与发布状态清单

## 2. 三层可自定义目录结构与一步建栏/建组/建页

Docs Studio 采用三层文档结构：**第一层顶栏栏目（`sectionId`）→ 第二层次级目录分组（`groupId`）→ 第三层文档页面（`path` / `contentFile`）**，并自动生成动态三级面包屑。

- 调用 `docs_list_pages` 获取真实的 `sections` 树（每项含 `id`、`label`、`indexPath`、`totalPages`、`groups: [{ id, title, indexPath, pages }]`）、`catalogManifestHash` 及每页所属 `groupId`。
- **方式 A · 一步同时建新顶栏栏目 + 新次级目录 + 新页面**（推荐，在 `docs_save_draft` 或 `docs_publish_direct` 的 `newPages` 中直接传）：
  - 必填：`title`、`slug`、`content`（及已有 `sectionId` 或 `newSection` 二选一）
  - 建新顶栏栏目：传 `newSection: { id: "blog", label: "博客" }`（或在同批次多页中传 `sectionId: "blog", ensureSectionLabel: "博客"`）
  - 建新次级目录：传 `newGroupTitle: "公司规范"`（自动生成分组 ID），或同时传 `groupId: "blog-company-rules", ensureGroupTitle: "公司规范"`（指定英文 ID 与中文标题）
  - 其余可选字段：`shortTitle`、`path`、`contentFile`、`summary`、`keywords`、`status`（`published` / `draft` / `hidden`）
  - **严禁直接传不存在的裸 `sectionId` 或 `groupId`**（服务端会明确拒绝并返回提示，避免生成孤页或退化英文分组）。
- **方式 B · 使用 `docs_manage_hierarchy` 批量编排三层目录**（单次支持 1~20 项原子操作）：
  - 第一层顶栏栏目：`add_section`、`rename_section`、`reorder_section`、`set_section_index`、`delete_section`（空栏目可删）
  - 第二层次级分组：`add_group`、`rename_group`、`reorder_group`、`delete_group`（空分组可删）
  - 第三层页面组织与元数据：`rename_page`、`move_page`、`reorder_page`、`update_page_meta`（支持改标题/摘要/关键词/`status`）
  - 支持 `mode: "draft"`（所有角色可用，可传 `requestId` 增量合并进已有草稿并保留草稿内文件修改）与 `mode: "publish"`（管理员专用，强制 `confirmationToken` 二段确认）。
- **删孤页安全保证**：删除某栏目/子分组下的唯一页面时，服务端自动保留空自定义顶栏栏目与空目录分组，不会级联清空目录结构。核心首页 `/` 与 `/swarmbrain` 受系统保护禁止删除或下架。

## 3. 标准文档编辑、体检与草稿全生命周期（所有角色适用）

1. **定位**：调用 `docs_list_pages` 或 `docs_search({ query, limit })` 定位目标文档；如需插入现有配图/视频，先调用 `media_list` 获取真实 `/media/...` 公共 URL。
2. **读取**：调用 `docs_read_page({ path }` 或 `{ file })` 读取最新正文，记录返回的 `file` 与 `contentHash`；如需对比历史版本可调用 `docs_page_history(action="list" | "read")`。
3. **预检（双模式）**：
   - 草稿安全与语法预检：`docs_validate({ files: { [file]: nextContent } })`
   - 全站质量体检（死链/未注册组件/缺失媒体/SEO）：不传 `files` 调用 `docs_validate({})`
4. **草稿管理**：
   - `docs_save_draft`：创建或传 `requestId` 增量更新私有草稿，务必传入 `baseFileHashes: { [file]: contentHash }` 启用 409 防并发覆盖。
   - `docs_list_requests` / `docs_get_request`：查看变更单列表与逐文件 Diff。
   - `docs_submit_request` / `docs_withdraw_request` / `docs_delete_request`：提交审核、撤回草稿或清理作废草稿。

## 4. 读者反馈、媒体与操作审计工具

- `media_list`：检索媒体库（支持按 `query`、`source`、`kind`、`unusedOnly` 过滤）并查看每张素材在站内的引用文档。
- `feedback_manage`：`action="list"` 查看读者评价与问题反馈；管理员可用 `action="update"` 更新处理状态（`open` / `in_progress` / `resolved` / `dismissed`）并写 `adminNote`。
- `audit_list`：分页查询操作审计日志（管理员可按成员/动作/关键字查全团队，编辑者自动限定查询本人记录）。

## 5. MDX 官方组件体系与硬性风格锁（保持全站视觉绝对统一）

服务端、实时预览与公网构建均已开启 **`strictDesignSystem` 硬性风格锁**：
- **严禁手写原生布局 HTML 与自定义样式**：任何 `<div>`、`<span>`、`<section>`、`<table>`、`<p>`、`<h1>`~`<h6>` 等原始 HTML 容器，以及任何组件/标签上的 `style`、`class`、`className` 属性，都会被服务端直接返回 `风格拦截` 拒绝写入。
- **严禁安全违规语法**：未注册 JSX、`import`/`export`、内联 JS 表达式、`<a ping>`、反斜杠协议相对 URL、>12 层 JSX 嵌套，以及硬编码真实密钥或内网 IP。
- **全部 10 套官方注册 MDX 文档原语**（按场景直接选用，严禁自己拼 HTML 卡片/徽章）：
  1. `<Callout type="info|tip|warn|warning|danger|failclosed" title="标题">正文内容</Callout>` — 提示/警示框
  2. `<CodeTabs tabs={[{ label: "Python", language: "python", code: \`...\` }, { label: "Node.js", language: "ts", code: \`...\` }]} />` — 多标签代码切换
  3. `<CodeBlock language="python" title="example.py" code={\`...\`} />` — 单语言代码块（常规优先用标准三反引号围栏代码块）
  4. `<ParamTable title="参数说明" filterable={true} params={[{ name: "...", type: "...", required: true, defaultVal: "...", description: "..." }]} />` — API/配置参数表
  5. `<StepList><Step number={1} title="步骤标题">说明</Step><Step number={2} title="下一步">说明</Step></StepList>` — 有序步骤条
  6. `<CardGrid cols={2}><NavCard to="/..." icon="quickstart|build|architecture|reference|terminal|robotics" code="OPTIONAL" title="标题" description="简介" /></CardGrid>` — 导航卡片网格
  7. `<ContractBanner status="Stable Public Contract" version="v1.0.0" importPath="@zkdx/swarmbrain" summary="契约说明" />` — 契约/版本状态横幅
  8. `<MetricStrip items={[{ value: "99.9%", label: "可用性", sub: "SLA" }, { value: "<1s", label: "原子回滚", sub: "软链切换" }]} />` — 核心指标条
  9. `<DocFigure src="/media/studio/xxx.png" alt="描述" caption="图注" />` — 带放大灯箱的配图
  10. `<ScreenshotShowcase slides={[{ label: "视角一", src: "/screenshots/a.png", alt: "标题", caption: "说明", highlights: ["要点 1"] }]} />` — 多视图截图切换器
- **全部 16 个官方架构图组件**（如 `<ThreeLayerArchitectureDiagram />`、`<SafetyLadderInteractive />` 等）：调用 `docs_get_authoring_guide` 或读取 `docs://authoring-guide` 获取实时完整清单。
- **允许的极少量语义内联/视频标签**：`<video src="/media/studio/xxx.mp4" controls playsInline width="100%" />`、`<kbd>`、`<br />`、`<sub>`/`<sup>`、`<details>`/`<summary>`（同样禁止附带 `style`/`className`）。
- 代码块与 `<CodeTabs>` 须保持规范缩进，且不在代码开头留无意义空行。

## 6. 管理员高危操作规范（`confirmationToken` 二段防篡改铁律）

仅当 `studio_whoami` 显示 `role === "admin"` 时，方可调用以下 **6 项生产变更工具**（`reviews_decide_request` 的 `reject` 分支无需二段确认，但须填写 `comment`）：

- `docs_publish_direct` — 跳过审核队列直接构建并切换公网（支持一步 `newSection` / `newGroupTitle` + 建页）
- `docs_delete_page` — 永久删除页面并重编公网（预检扫描反向死链 `backlinks`，保留空自定义栏目与空分组）
- `docs_manage_hierarchy`（`mode: "publish"`）— 直接发布三层目录结构变更到公网
- `reviews_decide_request`（`decision: "approve"`）— 批准变更单构建上线
- `releases_manage`（`action: "rollback"`）— 1 秒原子回滚线上版本（查询快照用 `action: "list"`）
- `portal_settings`（`action: "update"`）— 修改站点名、根标题、顶栏外链与中英文切换开关（读取用 `action: "get"`）

**严格二段确认流程（服务端强制校验）**：
1. **预检**：首次调用保持 `confirm: false`（或不传 `confirm`），获取服务端返回的 `requiresConfirmation: true`、`riskWarnings`、`impact` 与单次 `confirmationToken`（`zkdx_cfm_*`，5 分钟 TTL，绑定用户与参数 SHA-256 摘要）。
2. **等待人类确认**：将影响范围、受影响公网 URL、反向死链与风险警告清晰呈现给用户，**严禁擅自补传 `confirm: true`**。
3. **原样参数执行**：仅在用户明确同意后，使用**完全一致的参数 + `confirm: true` + `confirmationToken`** 重新调用；若参数有变或超时，必须重新执行第 1 步。
4. **回报结果与回滚指引**：告知新版本号（`release.version`）、受影响链接及 `riskNotice.rollbackHint` 提供的 1 秒回滚方式。

## 7. 并发冲突（409）与异常处理

- **409 文件/目录并发冲突**：重新调用 `docs_read_page` 或 `docs_list_pages` 拉取最新内容与 `contentHash` / `catalogManifestHash`，合并同事改动后再提交。
- **400 `confirmationToken` 无效/防篡改拦截**：令牌超时（>5 分钟）、已消费或参数不一致，重新以 `confirm: false` 预检并请用户再次确认。
- **429 请求过频**：MCP 端点限流 180 次/分钟，收到 429 按 `Retry-After` 等待后重试，并尽量将多文件/多目录操作合并到单次请求中。
