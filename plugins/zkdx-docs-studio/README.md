# 沌序科技 Docs Studio (`zkdx-docs-studio` · `v2.0.0-beta.1`)

> **Beta 预览版本提示**：当前发布为 `2.0.0-beta.1`（公测版），核心 MCP 工具、OIDC 鉴权与 `confirmationToken` 安全护栏已上线，但工具参数与协作细节仍可能随 Docs Studio 迭代微调。正式生产变更请优先走草稿提审闭环。

官方 AI 智能体插件，将 [沌序科技开发者文档工作台（Docs Studio v2.0）](https://developers.sys-forge.com/studio/) 的远程 Streamable HTTP MCP、三层目录 MDX 协作 Skill、`confirmationToken` 单次防篡改二段确认护栏与带 `BETA` 徽章的光棱矢量图标打包为统一插件，一套源码同时适配 **Antigravity、Claude Code、Cursor、Gemini CLI、OpenAI Codex CLI 与 VS Code Copilot**。

## v2.0.0 核心能力

- **OpenID 认证的 OIDC / OAuth 2.1 一键登录授权**：首次连接远程 MCP（`https://developers.sys-forge.com/studio/api/mcp`）时，自动通过 RFC 9728（`/.well-known/oauth-protected-resource`）发现由 OpenID Foundation 认证库 `oidc-provider` 驱动的授权服务（`/studio/oidc`），经 RFC 8414 / RFC 7591 动态注册并在浏览器完成 PKCE S256 授权；支持 Refresh Token 轮换与重放吊销，改密或账号停用时即时吊销全部授权。
- **继承完整账号权限（RBAC）**：智能体严格继承登录账号在 Docs Studio 中的角色权限（`editor` 支持检索、体检、三层目录改稿、新建页面草稿与提交审核；`admin` 额外支持审核批复、直发、删页、1 秒回滚与站点顶栏配置），所有变更完整计入个人操作审计日志。
- **`confirmationToken` 单次防篡改二段确认保护**：直发上线、删页（含反向死链扫描，且删除唯一页时保留空自定义顶栏栏目与空目录分组）、批准发布、回滚线上版本及修改站点全局配置均强制要求 `confirm: false` 预检签发 5 分钟单次 `confirmationToken`（绑定用户与参数 SHA-256 摘要），经用户明确确认后方可原样参数提交执行。
- **16 个 MCP 工具 + 2 项只读规范资源**：支持 MCP 协议 `2025-11-25` ~ `2024-11-05`、`structuredContent` 与 JSON-RPC 批量请求（单批最多 32 条），内置 `docs://authoring-guide` 与 `docs://manifest` 资源和 `docs_validate` 草稿/全站双模式体检。

## 包含组件

| 类型 | 名称 | 说明 |
| --- | --- | --- |
| Remote MCP | `api`（Antigravity 命名空间 `zkdx-docs-studio_api`）/ `zkdx-docs-studio` | 指向 `https://developers.sys-forge.com/studio/api/mcp` 的 16 个工具 + 2 项资源 |
| Skill | `docs-studio-authoring` | 三层目录新建页、双模式 MDX 体检、防冲突草稿提审与 `confirmationToken` 二段确认工作流 |
| Rule | `rules/AGENTS.md`（及 Cursor `.mdc`） | 始终生效的防冲突哈希、MDX 安全与代码缩进规范、Schema 约束及高危防篡改护栏 |
| Brand Asset | `assets/logo.svg` | 沌序科技曜黑光棱矢量徽标（明暗双主题与 24px–128px 多尺寸高对比适配） |

## 快速安装与卸载

在仓库根目录执行对应平台的安装命令：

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

安装完成后，在对应客户端的插件/MCP 管理界面点击 **Sign in / Connect** 登录你的 Docs Studio 账号即可开始使用。若客户端暂不支持自动 OAuth，可在 Docs Studio 右上角头像 → **个人中心 → MCP 接入与令牌** 中生成个人访问令牌（`zkdx_pat_*`）作为备用方式。
