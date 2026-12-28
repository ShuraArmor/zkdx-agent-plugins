# 沌序科技 Docs Studio Plugin (`zkdx-docs-studio`)

官方 AI 智能体插件，将 [沌序科技开发者文档工作台（Docs Studio）](https://developers.sys-forge.com/studio/) 的远程 Streamable HTTP MCP、标准 MDX 协作 Skill 与高危操作安全护栏打包为统一插件，一套源码同时适配 **Antigravity、Claude Code、Cursor、Gemini CLI、OpenAI Codex CLI 与 VS Code Copilot**。

## 核心能力

- **浏览器 OAuth 2.1 一键登录授权**：首次连接远程 MCP（`https://developers.sys-forge.com/studio/api/mcp`）时，自动通过 RFC 9728 / RFC 8414 发现授权服务，在浏览器打开 Docs Studio 授权确认页完成 PKCE S256 登录，无需手动复制密码或配置文件。
- **继承完整账号权限（RBAC）**：智能体严格继承登录账号在 Docs Studio 中的角色权限（`editor` 可读、搜索、校验、存草稿、提审；`admin` 额外支持审核批复、直发、删页、回滚与站点配置），且所有修改都会计入对应用户的操作审计日志。
- **高危变更二段确认保护**：直发上线、删页（含反向死链扫描）、批准发布、回滚线上版本及修改站点全局设置均内置服务端两步确认，智能体必须先向你展示风险摘要并获得明确同意后才会执行。
- **内置 MDX 协作 Skill 与护栏规则**：自动引导智能体遵循 `读取 → 校验 → 防冲突保存草稿 → 提交审核` 闭环，避免误写非法 JSX 或静默覆盖他人修改。

## 包含组件

| 类型 | 名称 | 说明 |
| --- | --- | --- |
| Remote MCP | `docs-studio` / `zkdx-docs-studio` | 指向 `https://developers.sys-forge.com/studio/api/mcp` 的 16 个文档/审核/发布工具 |
| Skill | `docs-studio-authoring` | 完整文档编辑、MDX 校验、冲突处理与管理员二段确认工作流 |
| Rule | `rules/AGENTS.md`（及 Cursor `.mdc`） | 始终生效的防冲突哈希、MDX 安全校验与高危二次确认护栏 |
| Brand Asset | `assets/logo.svg` | 沌序科技官方圆角徽标（浅色/深色主题高对比适配） |

## 快速安装

在仓库根目录执行对应平台的安装命令：

```powershell
# Windows PowerShell — 安装到 Antigravity（推荐）
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target antigravity

# 安装到其他平台（claude / cursor / gemini / codex / vscode）
powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target cursor
```

```bash
# macOS / Linux
./scripts/install.sh --target antigravity
```

安装完成后，在对应客户端的插件/MCP 管理界面点击 **Sign in / Connect** 登录你的 Docs Studio 账号即可开始使用。若客户端暂不支持自动 OAuth，可在 Docs Studio 右上角头像 → **个人中心 → MCP 接入与令牌** 中生成个人访问令牌（PAT）作为备用方式。
