#!/usr/bin/env bash
set -euo pipefail

TARGET="antigravity"
PLUGIN="zkdx-docs-studio"
WORKSPACE=""
UNINSTALL="0"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target|-t) TARGET="$2"; shift 2 ;;
    --plugin|-p) PLUGIN="$2"; shift 2 ;;
    --workspace|-w) WORKSPACE="$2"; shift 2 ;;
    --uninstall) UNINSTALL="1"; shift ;;
    -h|--help)
      cat <<'EOF'
Usage: ./scripts/install.sh [--target antigravity|claude|cursor|gemini|codex|vscode] [--plugin zkdx-docs-studio] [--workspace /path] [--uninstall]
EOF
      exit 0
      ;;
    *) echo "Unknown argument: $1" >&2; exit 1 ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
PLUGIN_SRC="${REPO_ROOT}/plugins/${PLUGIN}"

if [[ ! -d "${PLUGIN_SRC}" ]]; then
  echo "Plugin not found: ${PLUGIN_SRC}" >&2
  exit 1
fi

merge_json_map() {
  local target_file="$1"
  local root_key="$2"
  local snippet_file="$3"
  local mode="$4" # merge | remove
  node -e '
    const fs = require("fs");
    const path = require("path");
    const [targetFile, rootKey, snippetFile, mode] = process.argv.slice(1);
    const snippet = JSON.parse(fs.readFileSync(snippetFile, "utf8"));
    let doc = {};
    if (fs.existsSync(targetFile)) {
      const raw = fs.readFileSync(targetFile, "utf8").trim();
      if (raw) doc = JSON.parse(raw);
    } else if (mode === "remove") {
      process.exit(0);
    }
    doc[rootKey] = doc[rootKey] && typeof doc[rootKey] === "object" ? doc[rootKey] : {};
    for (const [k, v] of Object.entries(snippet[rootKey] || {})) {
      if (mode === "remove") delete doc[rootKey][k];
      else doc[rootKey][k] = v;
    }
    fs.mkdirSync(path.dirname(targetFile), { recursive: true });
    fs.writeFileSync(targetFile, JSON.stringify(doc, null, 2) + "\n", "utf8");
  ' "$target_file" "$root_key" "$snippet_file" "$mode"
}

case "${TARGET}" in
  antigravity)
    DEST="${HOME}/.gemini/config/plugins/${PLUGIN}"
    if [[ "${UNINSTALL}" == "1" ]]; then
      rm -rf "${DEST}"
      echo "[antigravity] Removed plugin directory: ${DEST}"
      exit 0
    fi
    rm -rf "${DEST}"
    mkdir -p "${DEST}"
    for item in plugin.json mcp_config.json hooks.json README.md assets rules skills agents; do
      if [[ -e "${PLUGIN_SRC}/${item}" ]]; then
        cp -R "${PLUGIN_SRC}/${item}" "${DEST}/"
      fi
    done
    echo "[antigravity] Installed '${PLUGIN}' to: ${DEST}"
    echo "  Next: Open Antigravity Plugins Manager -> '${PLUGIN}' -> Sign in / Connect via OAuth 2.1."
    ;;

  cursor)
    BASE_DIR="${WORKSPACE:-${HOME}}"
    MCP_FILE="${BASE_DIR}/.cursor/mcp.json"
    SNIPPET="${PLUGIN_SRC}/clients/cursor-mcp.json"
    if [[ "${UNINSTALL}" == "1" ]]; then
      merge_json_map "${MCP_FILE}" "mcpServers" "${SNIPPET}" "remove"
      echo "[cursor] Removed '${PLUGIN}' from ${MCP_FILE}"
      exit 0
    fi
    merge_json_map "${MCP_FILE}" "mcpServers" "${SNIPPET}" "merge"
    if [[ -n "${WORKSPACE}" && -d "${PLUGIN_SRC}/.cursor/rules" ]]; then
      mkdir -p "${WORKSPACE}/.cursor/rules"
      cp -R "${PLUGIN_SRC}/.cursor/rules/." "${WORKSPACE}/.cursor/rules/"
    fi
    echo "[cursor] Merged MCP server into: ${MCP_FILE}"
    ;;

  vscode)
    BASE_DIR="${WORKSPACE:-$(pwd)}"
    MCP_FILE="${BASE_DIR}/.vscode/mcp.json"
    SNIPPET="${PLUGIN_SRC}/clients/vscode-mcp.json"
    if [[ "${UNINSTALL}" == "1" ]]; then
      merge_json_map "${MCP_FILE}" "servers" "${SNIPPET}" "remove"
      echo "[vscode] Removed '${PLUGIN}' from ${MCP_FILE}"
      exit 0
    fi
    merge_json_map "${MCP_FILE}" "servers" "${SNIPPET}" "merge"
    echo "[vscode] Merged MCP server into: ${MCP_FILE}"
    ;;

  codex)
    MARKETPLACE="zkdx-agent-plugins"
    SELECTOR="${PLUGIN}@${MARKETPLACE}"
    if command -v codex >/dev/null 2>&1; then
      if [[ "${UNINSTALL}" == "1" ]]; then
        codex plugin remove "${SELECTOR}"
        echo "[codex] Removed native plugin '${SELECTOR}'"
        exit 0
      fi
      codex plugin marketplace add "${REPO_ROOT}" || true
      codex plugin add "${SELECTOR}"
      echo "[codex] Installed native plugin '${SELECTOR}'"
      echo "  Next: Run 'codex plugin list --marketplace ${MARKETPLACE}' and complete OAuth 2.1 login on first use."
      exit 0
    fi
    CODEX_CFG="${HOME}/.codex/config.toml"
    HEADER="[mcp_servers.zkdx_docs_studio]"
    if [[ "${UNINSTALL}" == "1" ]]; then
      echo "[codex] 'codex' CLI not found; remove ${HEADER} manually from ${CODEX_CFG}"
      exit 0
    fi
    mkdir -p "${HOME}/.codex"
    if [[ -f "${CODEX_CFG}" ]] && grep -Fq "${HEADER}" "${CODEX_CFG}"; then
      echo "[codex] ${HEADER} already configured in ${CODEX_CFG}"
    else
      cat >> "${CODEX_CFG}" <<'EOF'

# Added by zkdx-agent-plugins (zkdx-docs-studio)
[mcp_servers.zkdx_docs_studio]
url = "https://developers.sys-forge.com/studio/api/mcp"
oauth_resource = "https://developers.sys-forge.com/studio/api/mcp"
enabled = true
EOF
      echo "[codex] Appended ${HEADER} to ${CODEX_CFG}"
    fi
    echo "  Next: Run 'codex plugin marketplace add \"${REPO_ROOT}\"' && 'codex plugin add ${SELECTOR}'"
    ;;

  claude)
    MARKETPLACE="zkdx-agent-plugins"
    SELECTOR="${PLUGIN}@${MARKETPLACE}"
    if command -v claude >/dev/null 2>&1; then
      if [[ "${UNINSTALL}" == "1" ]]; then
        claude plugin uninstall "${SELECTOR}"
        echo "[claude] Uninstalled '${SELECTOR}'"
        exit 0
      fi
      claude plugin marketplace add "${REPO_ROOT}" || claude plugin marketplace update "${MARKETPLACE}"
      claude plugin install "${SELECTOR}"
      echo "[claude] Installed '${SELECTOR}'"
      echo "  Next: Launch 'claude' -> run '/mcp' to authorize via OAuth 2.1, then invoke '/${PLUGIN}:docs-studio-authoring'."
      exit 0
    fi
    echo "[claude] Plugin marketplace ready at: ${REPO_ROOT}"
    echo "  Install:      claude plugin install ${PLUGIN} --marketplace \"${REPO_ROOT}\""
    echo "  Dev session:  claude --plugin-dir \"${PLUGIN_SRC}\""
    ;;

  gemini)
    echo "[gemini] Extension directory: ${PLUGIN_SRC}"
    echo "  Link locally: gemini extensions link \"${PLUGIN_SRC}\""
    ;;

  *)
    echo "Unsupported target: ${TARGET}" >&2
    exit 1
    ;;
esac
