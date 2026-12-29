---
name: zkdx-docs-studio
displayName: "沌序科技 Docs Studio (Beta)"
version: "2.0.0-beta.5"
description: "[Beta] 接入沌序科技 Docs Studio 远程 MCP（22 工具）：OIDC 登录后支持三层目录管理、MDX 设计系统风格锁校验与 confirmationToken 二段确认发布。"
keywords:
  - zkdx
  - docs-studio
  - swarmbrain
  - mdx
  - 沌序科技
  - 开发者文档
---

# 沌序科技 Docs Studio Kiro Power（v2.1）

本 Power 将沌序科技 Docs Studio 远程 MCP 服务（`https://developers.sys-forge.com/studio/api/mcp`，22 个工具 + 2 项资源）与 MDX 写作护栏按需加载到当前会话。

## 核心工作流与强约束

1. **先读后改，保留防冲突哈希**：修改任何文档前先调用 `docs_read_page` 获取最新正文与 `contentHash`，写入时必须携带 `baseFileHashes`；调整目录结构时携带 `docs_list_pages` 返回的 `catalogManifestHash`（`baseCatalogHash`）。
2. **严格遵守设计系统风格锁与 MDX 安全规范**：提交草稿或直发前必须先调用 `docs_validate({ files })`。正文仅允许标准 Markdown + 官方注册的 10 套 MDX 原语（`Callout` / `CodeTabs` / `CodeBlock` / `ParamTable` / `StepList`+`Step` / `CardGrid`+`NavCard` / `ContractBanner` / `MetricStrip` / `DocFigure` / `ScreenshotShowcase`）+ 16 个官方架构图 + 必要内联/视频标签；禁止原生布局 HTML 标签（`<div>`/`<span>`/`<section>`/`<table>`/`<p>`/`<h1>`~`<h6>`）及任何 `style`/`class`/`className`。
3. **高危操作必须走 `confirmationToken` 单次防篡改二段确认**：执行 `docs_publish_direct`、`docs_delete_page`、`docs_manage_hierarchy(mode="publish")`、`reviews_decide_request(decision="approve")`、`releases_manage(action="rollback")` 或 `portal_settings(action="update")` 时，首次必须保持 `confirm: false` 预检，向用户展示风险与 `backlinks` 后，再以完全一致的参数 + `confirm: true` + `confirmationToken` 提交。
4. **完整工作流手册**：参见同目录 `skills/docs-studio-authoring/SKILL.md` 与 `rules/AGENTS.md`。
