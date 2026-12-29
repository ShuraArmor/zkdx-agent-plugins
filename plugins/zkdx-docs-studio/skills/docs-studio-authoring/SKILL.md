---
name: docs-studio-authoring
description: >-
  Use whenever the user wants to read, search, edit, create, validate, review,
  publish, or roll back Chaos & Order (沌序科技) developer documentation on Docs
  Studio v2.0 via its remote MCP server. Covers OpenID-certified OAuth 2.1
  (OIDC) authorization, 3-layer hierarchy authoring, strict MDX validation,
  conflict-safe draft submission, and mandatory single-use confirmationToken
  two-step confirmation for high-risk admin actions.
---

# 沌序科技 Docs Studio v2.0 · 文档协同与提审工作流

通过 Docs Studio 远程 Streamable HTTP MCP（`https://developers.sys-forge.com/studio/api/mcp`，协议版本 `2025-11-25` ~ `2024-11-05`，含 16 个工具与 2 项只读资源）协助用户完成开发者文档的检索、编写、安全预检、草稿提审与管理员审发。

## 1. 首次连接、身份确认与规范资源

1. 会话开始先调用 `studio_whoami`，确认当前授权账号、角色（`admin` / `editor`）、令牌类型（`oauth` 或 `pat`）与当前线上版本（`liveRelease`）。
2. 若返回 `401 Unauthorized`：Docs Studio 后端使用 OpenID Foundation 认证的 `oidc-provider`（发行方 `/studio/oidc`），支持浏览器 OAuth 2.1 + PKCE S256 自动发现；改密或停用账号会即时吊销所有 OIDC 授权与令牌。请引导用户在插件管理页点击登录/重新授权，或在工作台右上角头像 → **个人中心 → MCP 接入与令牌** 签发备用个人令牌（`zkdx_pat_*`）。
3. 编写复杂 MDX 组件或规划新页面位置前，可调用 `docs_get_authoring_guide` 或直接读取 MCP 资源：
   - `docs://authoring-guide` — 本站合法 MDX 组件语法、安全红线与当前栏目/子分组清单
   - `docs://manifest` — 当前全站 `docs-manifest.json` 完整目录与发布状态清单

## 2. 三层可自定义目录结构与新建页面规范

Docs Studio v2.0 采用三层文档结构：**第一层顶栏栏目（`sectionId`）→ 第二层目录分组（`groupId` / `sidebarGroupId`）→ 第三层文档页面（`path` / `contentFile`）**，页面顶部动态展示三级面包屑。

- 调用 `docs_list_pages` 获取 `sections`（含嵌套 `groups: [{ id, title }]`）、`catalogManifestHash` 及页面清单（支持按 `sectionId` 与 `status` 过滤）。
- 在 `docs_save_draft` 或 `docs_publish_direct` 中通过 `newPages` 新建页面时，须严格遵守输入 Schema（服务端启用 `additionalProperties: false`，传未定义字段会直接返回 400）：
  - 必填：`title`、`sectionId`、`slug`（路由末段英文 slug，如 `mcp-integration`）、`content`
  - 可选：`shortTitle`、`groupId`（或 `sidebarGroupId`）、`path`、`contentFile`、`summary`、`status`（`published` / `draft` / `hidden`；`editor` 角色草稿默认建为 `published` 待审态）
- **删除单页安全保证**：删除某空栏目/子分组下的唯一页面时，服务端仅移除该页面并清理其 `indexPath`，**完整保留所属自定义顶栏栏目与空目录分组**，不会发生级联误删。核心首页 `/` 与 `/swarmbrain` 受系统保护禁止删除。

## 3. 标准文档编辑、质量体检与提审闭环（所有角色推荐）

1. **定位**：调用 `docs_list_pages` 或 `docs_search({ query, limit })` 定位目标文档路由与文件。
2. **读取**：调用 `docs_read_page({ path }` 或 `{ file })` 读取最新正文，记录返回的 `file` 与 `contentHash`。
3. **预检（双模式）**：
   - **草稿预检**：调用 `docs_validate({ files: { [file]: nextContent } })`，验证 MDX 语法与安全护栏。
   - **全站体检**：不传 `files` 直接调用 `docs_validate({})`，扫描全站死链、未注册组件、缺失媒体与 SEO，返回 `stats` / `summary` / `issues`。
4. **保存草稿**：调用 `docs_save_draft`，传入清晰的 `title`、`files`（及可选 `newPages`、`description`、`requestId` 增量更新）和 `baseFileHashes: { [file]: contentHash }`。草稿仅作者本人可见，不影响公网。
5. **查看与提审**：向用户展示 `diffSummary`（或调用 `docs_get_request` 查看逐文件 hunk 差异）；经用户确认后调用 `docs_submit_request({ requestId })` 推入审核队列。需要撤回修改时可调用 `docs_withdraw_request({ requestId })`。

## 4. MDX 合法组件与格式规范

仅允许使用本站已注册的 4 类组件（严禁未注册 JSX、`import`/`export`、`<a ping>`、反斜杠协议相对链接、CSS 反斜杠转义、危险 `style` 属性、>12 层 JSX 嵌套，以及硬编码真实 API Key 或内网 IP）：

- `<Callout type="info|tip|warning|danger" title="...">内容</Callout>`
- `<CodeTabs tabs={[{ label: "Python", language: "python", code: `...` }, { label: "Node.js", language: "ts", code: `...` }]} />`
- `<ParamTable title="..." filterable={false} params={[{ name: "...", type: "...", required: true, defaultVal: "...", description: "..." }]} />`
- `<CardGrid cols={2}><NavCard to="/..." icon="quickstart|architecture|build|reference" title="..." description="..." /></CardGrid>`

**代码格式要求**：所有围栏代码块与 `<CodeTabs>` 内的代码必须保持规范缩进，且不要在代码第一行留多余空行。

## 5. 管理员高危操作规范（`confirmationToken` 二段防篡改铁律）

仅当 `studio_whoami` 显示 `role === "admin"` 时，方可调用以下 5 项生产变更工具（`reviews_decide_request` 的 `reject` 分支无需二段确认，但须填写 `comment`）：

- `docs_publish_direct` — 跳过审核队列直接构建并原子切换公网
- `docs_delete_page` — 永久删除页面并重编公网（预检自动扫描站内反向引用 `backlinks` 死链）
- `reviews_decide_request`（`decision: "approve"`）— 批准变更单构建上线
- `releases_manage`（`action: "rollback"`）— 1 秒原子回滚线上版本（查询快照用 `action: "list"`）
- `portal_settings`（`action: "update"`）— 修改全站站点名、根标题与顶栏外链（读取用 `action: "get"`）

**严格二段确认流程（服务端强制校验）**：
1. **预检**：首次调用时保持 `confirm: false`（或不传 `confirm`），获取服务端返回的 `requiresConfirmation: true`、`riskWarnings`、`impact`（含 `fileDiffs` / `affectedUrls` / `backlinks`）以及单次有效的 `confirmationToken`（形如 `zkdx_cfm_...`，有效期 **5 分钟**，与当前用户 ID、操作名和参数 SHA-256 摘要强绑定）。
2. **向用户汇报并等待确认**：将影响范围、受影响公网 URL、反向死链清单（如有）与风险警告完整呈现给用户，**严禁擅自补传 `confirm: true`**。
3. **带令牌执行**：仅在用户明确同意后，使用**与预检完全一致的参数**，加上 `confirm: true` 与 `confirmationToken` 重新调用；若参数发生任何修改或令牌过期，必须重新执行第 1 步获取新令牌。
4. **执行后反馈**：向用户汇报新生成的发布版本号（`release.version`）、受影响公网链接，以及 `riskNotice.rollbackHint` 提供的 1 秒回滚指引。

## 6. 并发冲突（409）与常见异常处理

- **409 并发冲突**：写入或直发返回 409 说明线上文档在你读取之后已被其他同事更新。请重新调用 `docs_read_page` 拉取最新版本与新 `contentHash`，保留同事改动后安全合并再提交，严禁绕过哈希强行覆盖。
- **400 `confirmationToken` 校验失败**：令牌已过期（>5 分钟）、已被单次消费或参数与预检不一致，重新以 `confirm: false` 预检并请用户再次确认即可。
- **429 请求过频**：MCP 端点限流 180 次/分钟，收到 429 时请按 `Retry-After` 等待后重试，并尽量将多文件改动合并到单次 `docs_save_draft` / `docs_validate` 调用中。
