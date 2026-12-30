---
name: zkdx-docs-studio
displayName: "沌序科技 Docs Studio (Beta)"
version: "2.0.0-beta.6"
description: "[Beta] 连接沌序科技 Docs Studio，通过 OAuth 登录读写开发者文档、管理目录、校验 MDX 格式并提交审核或发布。"
keywords:
  - zkdx
  - docs-studio
  - swarmbrain
  - mdx
  - 沌序科技
  - 开发者文档
---

# 沌序科技 Docs Studio（Kiro Power）

按需加载 Docs Studio 远程 MCP（`https://developers.sys-forge.com/studio/api/mcp`，22 个工具、2 项只读资源）及文档编辑规则。

## 基本约束

1. **先读后改，带上哈希**：修改文档前先调 `docs_read_page` 拿到最新正文与 `contentHash`，保存时传 `baseFileHashes`；调整目录结构时传 `docs_list_pages` 返回的 `catalogManifestHash`（`baseCatalogHash`）。
2. **先校验 MDX，不写布局 HTML**：提交草稿或直发前先调 `docs_validate({ files })`。正文只用标准 Markdown、官方 10 个 MDX 组件（`Callout`、`CodeTabs`、`CodeBlock`、`ParamTable`、`StepList`+`Step`、`CardGrid`+`NavCard`、`ContractBanner`、`MetricStrip`、`DocFigure`、`ScreenshotShowcase`）、16 个架构图组件及必要内联/视频标签；禁止 `<div>`、`<span>`、`<section>`、`<table>`、`<p>`、`<h1>`~`<h6>` 以及 `style`/`class`/`className`。
3. **高危操作二次确认（`confirmationToken`）**：执行 `docs_publish_direct`、`docs_delete_page`、`docs_manage_hierarchy(mode="publish")`、`reviews_decide_request(decision="approve")`、`releases_manage(action="rollback")` 或 `portal_settings(action="update")` 时，首次保持 `confirm: false` 预检，向用户展示改动影响与 `backlinks` 并确认后，再用完全一致的参数加上 `confirm: true` 和 `confirmationToken` 执行。
4. **按三级角色操作**：`owner`（唯一超级管理员）与 `admin`（管理员）拥有完整文档发布、审批、删页、回滚与站点配置权限；`editor`（编辑者）仅走草稿与提审流程；成员与账号权限治理仅在网页工作台完成。
5. **完整流程说明**：见同目录 `skills/docs-studio-authoring/SKILL.md` 和 `rules/AGENTS.md`。
