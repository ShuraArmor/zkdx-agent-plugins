# 多平台 AI 智能体插件适配架构指南

本文档说明 `zkdx-agent-plugins` 如何用**一套核心内容**（同一套 Remote MCP 服务端、同一份业务 Skill、同一份安全护栏规则、同一张品牌光棱 Logo）同时适配主流智能体平台，并解释 Antigravity 等宿主平台的插件管理界面是如何生成的。

---

## 1. Antigravity 的「插件管理界面」是如何做出来的？

很多开发者第一次在 Antigravity 里装 Gmail / Figma / Canva 插件时，会以为插件自带了一套 React 管理界面。实际上，**插件包里没有任何前端页面代码**——宿主客户端根据声明式清单自动渲染整个详情页：

| 界面区域 | 数据来源 | 说明 |
| --- | --- | --- |
| 图标、名称、版本、简介、主页链接 | `plugin.json` | 仅允许官方白名单顶层字段（`name` / `displayName` / `version` / `description` / `logo` / `author` / `homepage` / `repository` / `suggestedPrompts` / `disabled`）；未知字段会被静默丢弃 |
| 推荐快捷提问卡片 | `plugin.json` → `suggestedPrompts` | 最多 3 条，渲染在插件卡片与详情页 |
| 启用 / 停用 / 卸载开关 | 宿主内置 | 由 Language Server 统一写入受保护状态，修改后热生效 |
| **登录授权 / 账号连接区（Sign in / Connect）** | 两种机制（见下文） | 通用标准是 **Remote MCP + OAuth 2.1（OIDC）**；Gmail 属于 Google 官方专属 CLI 鉴权机制 |
| 提供的能力清单（Skills / Rules / MCP Tools） | `skills/`、`rules/AGENTS.md`、`mcp_config.json` | 自动扫描并按 `<plugin_dir>_<server_key>` 命名空间隔离 |

### 为什么 Gmail 插件的登录区长得和 Figma / Canva / Docs Studio 略有不同？

1. **标准开放协议路线（推荐，跨全平台复用）**：Figma、Canva、Mobbin 以及我们的 **`zkdx-docs-studio` v2.0** 采用此路线。
   - 插件只声明远程 Streamable HTTP MCP 地址（`https://developers.sys-forge.com/studio/api/mcp`）。
   - 宿主发起探测请求，服务端返回 `401 Unauthorized` + `WWW-Authenticate: Bearer resource_metadata="https://developers.sys-forge.com/studio/.well-known/oauth-protected-resource", scope="studio:full"`（RFC 9728）。
   - 宿主自动发现由 OpenID Foundation 认证库 **`oidc-provider`** 驱动的授权发行方（`https://developers.sys-forge.com/studio/oidc`），读取授权服务器元数据（RFC 8414）、完成动态客户端注册（RFC 7591）并弹出浏览器完成 **OAuth 2.1 + PKCE S256** 授权。
   - 服务端原生支持 Refresh Token 轮换与重放家族吊销，以及改密/账号停用时即时失效全部 OIDC 授权；同一套协议在 **Antigravity、Claude Code、Cursor、Gemini CLI、Codex、VS Code** 均原生生效。
2. **Google 第一方专属 CLI 路线（Gmail 插件采用）**：
   - Gmail 插件不走 MCP，而是打包了签名 Go CLI（`binaries.json`）+ 沙箱策略（`policy.json`）+ Google 内部认证声明（`auth.json` / `remote_auth.json`）。
   - 宿主读取 `auth.json` 渲染多账号管理界面（支持 `personal` / `work` 标签）。该格式属于 Antigravity 内部私有协议，不可跨平台移植。
3. **进阶：如果将来确实想在对话或侧边栏嵌入自定义交互 UI？**
   - Antigravity 支持 **MCP Apps（SEP-1865）**：MCP Tool 返回 `_meta.ui.resourceUri = "ui://<app>/<view>"`，宿主会在沙箱 iframe 中渲染插件提供的单文件 HTML 应用，并通过 `@modelcontextprotocol/ext-apps` 的 `postMessage` JSON-RPC 双向调用 MCP Tool（例如做嵌入式文档 Diff 审批器或实时目录树侧边栏）。

---

## 2. 高危操作安全模型（`confirmationToken` 二段防篡改）

Docs Studio v2.0 服务端对 5 项高危生产变更工具（`docs_publish_direct`、`docs_delete_page`、`reviews_decide_request(approve)`、`releases_manage(rollback)`、`portal_settings(update)`）强制实施**单次防篡改确认令牌机制**：

1. 首次调用必须传入 `confirm: false`（或不传 `confirm`），服务端执行预检并签发 5 分钟单次有效令牌 `confirmationToken`（`zkdx_cfm_*`），与当前 `userId`、操作名和参数 SHA-256 摘要强绑定。
2. 插件内的 `rules/AGENTS.md`、`.cursor/rules/docs-studio.mdc` 与 `skills/docs-studio-authoring/SKILL.md` 同步要求智能体必须先向人类展示风险摘要、受影响 URL 与反向死链，经明确同意后再以**完全一致的参数 + `confirm: true` + `confirmationToken`** 重新发起调用。
3. 即使提示词注入尝试盲传 `confirm: true` 或在确认后篡改参数，服务端也会直接返回 `400` 拦截。

---

## 3. 六大智能体平台清单对照表

| 平台 | 插件 / 扩展清单 | 集市目录（Marketplace） | MCP 配置文件与传输键 | 技能目录 | 规则文件 | 安装命令 / 目录 |
| --- | --- | --- | --- | --- | --- | --- |
| **Antigravity** | `plugin.json` | 官方 Marketplace / 本地目录 | `mcp_config.json`（`mcpServers.<id>.url`） | `skills/<name>/SKILL.md` | `rules/AGENTS.md`（**禁止 frontmatter**） | `~/.gemini/config/plugins/<dir>/` |
| **Claude Code 2.1+** | `.claude-plugin/plugin.json` | 仓库根 `.claude-plugin/marketplace.json` | `.mcp.json`（`mcpServers.<id>.type="http", url`） | `skills/<name>/SKILL.md`（自动注册为 `/<plugin>:<skill>`） | `rules/AGENTS.md` | `claude plugin install <plugin> --marketplace <src>` |
| **OpenAI Codex 0.157+** | `.codex-plugin/plugin.json`（含 `interface` 与 PNG 图标） | 仓库根 `.agents/plugins/marketplace.json` | `.mcp.json`（或独立 `clients/codex-config.toml` → `~/.codex/config.toml`） | `skills/<name>/SKILL.md` + `agents/openai.yaml` | `rules/AGENTS.md` | `codex plugin marketplace add <src>` && `codex plugin add <plugin>@<marketplace>` |
| **Cursor** | `.cursor-plugin/plugin.json` | Cursor 插件目录 | `.mcp.json` / `~/.cursor/mcp.json`（`mcpServers.<id>.url`） | `skills/<name>/SKILL.md` | `.cursor/rules/*.mdc`（含 MDC frontmatter） | 合并进 `.cursor/mcp.json` |
| **Gemini CLI** | `gemini-extension.json` | Git 扩展源 | 内联 `mcpServers.<id>.httpUrl` | `skills/<name>/SKILL.md` | `contextFileName: "rules/AGENTS.md"` | `gemini extensions link <dir>` |
| **VS Code Copilot** | `.vscode/mcp.json` | — | `clients/vscode-mcp.json`（根键 `servers`，`type="http", url`） | Workspace instructions | Workspace instructions | 合并进 `.vscode/mcp.json` |

---

## 4. 单一真相源（Single Source of Truth）设计原则

在 `plugins/<plugin-name>/` 下：

- **业务资产只写一份**：`skills/`、`rules/AGENTS.md`、`assets/logo.svg`、`README.md`。
- **平台适配层极薄**：各平台只放声明式 JSON / TOML 适配壳，不复制业务逻辑。
- **安装器按平台裁剪**：`scripts/install.ps1` 和 `scripts/install.sh` 在安装到 Antigravity 时只拷贝 Antigravity 原生文件，不会把 `.claude-plugin/` 或 `clients/` 等无关目录污染到 `~/.gemini/config/plugins/`。
- **CI 合约门禁**：任何新增插件或修改清单前，运行 `npm test`（`scripts/validate-plugins.mjs`）自动校验字段白名单、跨平台版本号一致性、SVG 徽标安全规范、frontmatter 规范、护栏同步性与密钥零泄露。

---

## 5. 如何新增下一个业务插件？

后续扩展（例如 `zkdx-swarmbrain-ops`、`zkdx-gazebo-sim`、`zkdx-eval-runner`）只需三步：

1. 在 `plugins/<new-plugin>/` 下按 `zkdx-docs-studio` 结构创建清单、共享 `skills/`、`rules/AGENTS.md` 与 `assets/logo.svg`。
2. 运行 `npm test` 验证全平台清单合约通过。
3. 运行 `scripts/install.ps1 -Target antigravity -Plugin <new-plugin>` 本地联调并提交代码。
