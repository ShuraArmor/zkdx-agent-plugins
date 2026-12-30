#!/usr/bin/env bash
set -euo pipefail

TARGET="auto"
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
Usage: ./scripts/install.sh [--target auto|all|antigravity|claude|codex|cursor|vscode|gemini|zcode|trae|qoder|qwen|codebuddy|kimi|comate|windsurf|opencode|cline|roo|kiro|openclaw|zed|goose|junie] [--plugin zkdx-docs-studio] [--workspace /path] [--uninstall]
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

merge_json_path() {
  local target_file="$1"
  local dot_path="$2"
  local snippet_file="$3"
  local mode="$4" # merge | remove
  node -e '
    const fs = require("fs");
    const path = require("path");
    const [targetFile, dotPath, snippetFile, mode] = process.argv.slice(1);
    const keys = dotPath.split(".");
    const snippet = JSON.parse(fs.readFileSync(snippetFile, "utf8"));
    let entries = snippet;
    for (const k of keys) entries = entries && entries[k];
    if (!entries || typeof entries !== "object") {
      console.error(`Snippet ${snippetFile} missing path ${dotPath}`);
      process.exit(1);
    }
    let doc = {};
    if (fs.existsSync(targetFile)) {
      const raw = fs.readFileSync(targetFile, "utf8").trim();
      if (raw) doc = JSON.parse(raw);
    } else if (mode === "remove") {
      process.exit(0);
    }
    let node = doc;
    for (const k of keys) {
      if (!node[k] || typeof node[k] !== "object") {
        if (mode === "remove") process.exit(0);
        node[k] = {};
      }
      node = node[k];
    }
    for (const [k, v] of Object.entries(entries)) {
      if (mode === "remove") delete node[k];
      else node[k] = v;
    }
    fs.mkdirSync(path.dirname(targetFile), { recursive: true });
    fs.writeFileSync(targetFile, JSON.stringify(doc, null, 2) + "\n", "utf8");
  ' "$target_file" "$dot_path" "$snippet_file" "$mode"
}

sync_skills() {
  local dest_root="$1"
  local mode="$2" # install | remove
  local src_root="${PLUGIN_SRC}/skills"
  [[ -d "${src_root}" ]] || return 0
  for d in "${src_root}"/*; do
    [[ -d "${d}" ]] || continue
    local name
    name="$(basename "${d}")"
    if [[ "${mode}" == "remove" ]]; then
      rm -rf "${dest_root}/${name}"
    else
      mkdir -p "${dest_root}"
      rm -rf "${dest_root}/${name}"
      cp -R "${d}" "${dest_root}/${name}"
    fi
  done
}

sync_rule() {
  local src="$1"
  local dst="$2"
  local mode="$3" # install | remove
  if [[ "${mode}" == "remove" ]]; then
    rm -f "${dst}"
  elif [[ -f "${src}" ]]; then
    mkdir -p "$(dirname "${dst}")"
    cp "${src}" "${dst}"
  fi
}

detect_targets() {
  local out=()
  if [[ -d "${HOME}/.gemini/config" ]] || command -v agy >/dev/null 2>&1; then out+=(antigravity); fi
  if command -v claude >/dev/null 2>&1 || [[ -d "${HOME}/.claude" ]]; then out+=(claude); fi
  if command -v codex >/dev/null 2>&1 || [[ -d "${HOME}/.codex" ]]; then out+=(codex); fi
  if [[ -d "${HOME}/.cursor" ]]; then out+=(cursor); fi
  if command -v gemini >/dev/null 2>&1; then out+=(gemini); fi
  if command -v zcode >/dev/null 2>&1 || [[ -d "${HOME}/.zcode" ]]; then out+=(zcode); fi
  if [[ -d "${HOME}/.trae" ]]; then out+=(trae); fi
  if [[ -d "${HOME}/.qoder" ]]; then out+=(qoder); fi
  if command -v qwen >/dev/null 2>&1 || [[ -d "${HOME}/.qwen" ]]; then out+=(qwen); fi
  if [[ -d "${HOME}/.codebuddy" ]]; then out+=(codebuddy); fi
  if command -v kimi >/dev/null 2>&1 || [[ -d "${HOME}/.kimi-code" ]]; then out+=(kimi); fi
  if [[ -d "${HOME}/.comate" ]]; then out+=(comate); fi
  if [[ -d "${HOME}/.codeium/windsurf" ]]; then out+=(windsurf); fi
  if command -v opencode >/dev/null 2>&1 || [[ -d "${HOME}/.config/opencode" ]]; then out+=(opencode); fi
  if [[ -d "${HOME}/.cline" ]]; then out+=(cline); fi
  if [[ -d "${HOME}/.kiro" ]]; then out+=(kiro); fi
  if command -v openclaw >/dev/null 2>&1 || [[ -d "${HOME}/.openclaw" ]]; then out+=(openclaw); fi
  if [[ -d "${HOME}/.config/zed" ]]; then out+=(zed); fi
  if [[ -d "${HOME}/.config/goose" ]]; then out+=(goose); fi
  if [[ -d "${HOME}/.junie" ]]; then out+=(junie); fi
  if [[ -n "${WORKSPACE}" ]]; then out+=(vscode); fi
  if [[ ${#out[@]} -gt 0 ]]; then
    printf '%s\n' "${out[@]}"
  fi
}

install_target() {
  local platform="$1"
  local mode="merge"
  local smode="install"
  if [[ "${UNINSTALL}" == "1" ]]; then
    mode="remove"
    smode="remove"
  fi
  local agents_rule="${PLUGIN_SRC}/rules/AGENTS.md"
  local marketplace="zkdx-agent-plugins"
  local selector="${PLUGIN}@${marketplace}"

  case "${platform}" in
    antigravity)
      local dest="${HOME}/.gemini/config/plugins/${PLUGIN}"
      if [[ "${UNINSTALL}" == "1" ]]; then
        rm -rf "${dest}"
        echo "[antigravity] Removed plugin directory: ${dest}"
        return
      fi
      rm -rf "${dest}"
      mkdir -p "${dest}"
      for item in plugin.json mcp_config.json hooks.json README.md assets rules skills agents; do
        if [[ -e "${PLUGIN_SRC}/${item}" ]]; then
          cp -R "${PLUGIN_SRC}/${item}" "${dest}/"
        fi
      done
      echo "[antigravity] Installed '${PLUGIN}' to: ${dest}"
      echo "  Next: Open Antigravity Plugins Manager -> '${PLUGIN}' -> Sign in / Connect via OAuth 2.1."
      ;;

    claude)
      if command -v claude >/dev/null 2>&1; then
        if [[ "${UNINSTALL}" == "1" ]]; then
          claude plugin uninstall "${selector}"
          echo "[claude] Uninstalled '${selector}'"
          return
        fi
        claude plugin marketplace add "${REPO_ROOT}" || claude plugin marketplace update "${marketplace}"
        claude plugin install "${selector}"
        claude plugin update "${selector}" >/dev/null 2>&1 || true
        echo "[claude] Installed '${selector}' (SKILL.md + remote OIDC MCP)."
        return
      fi
      echo "[claude] Install via: claude plugin install ${PLUGIN} --marketplace ShuraArmor/zkdx-agent-plugins"
      ;;

    codex)
      if command -v codex >/dev/null 2>&1; then
        if [[ "${UNINSTALL}" == "1" ]]; then
          codex plugin remove "${selector}"
          echo "[codex] Removed '${selector}'"
          return
        fi
        codex plugin marketplace add "${REPO_ROOT}" || true
        codex plugin add "${selector}"
        echo "[codex] Installed native plugin '${selector}'"
        return
      fi
      local codex_cfg="${HOME}/.codex/config.toml"
      if [[ "${UNINSTALL}" == "1" ]]; then
        echo "[codex] Remove [mcp_servers.zkdx_docs_studio] manually from ${codex_cfg}"
        return
      fi
      mkdir -p "${HOME}/.codex"
      if [[ ! -f "${codex_cfg}" ]] || ! grep -Fq "[mcp_servers.zkdx_docs_studio]" "${codex_cfg}"; then
        cat >> "${codex_cfg}" <<'EOF'

# Added by zkdx-agent-plugins (zkdx-docs-studio)
[mcp_servers.zkdx_docs_studio]
url = "https://developers.sys-forge.com/studio/api/mcp"
oauth_resource = "https://developers.sys-forge.com/studio/api/mcp"
enabled = true
EOF
      fi
      echo "[codex] Configured fallback MCP in ${codex_cfg}"
      ;;

    cursor)
      local base="${WORKSPACE:-${HOME}}"
      merge_json_path "${base}/.cursor/mcp.json" "mcpServers" "${PLUGIN_SRC}/clients/cursor-mcp.json" "${mode}"
      sync_skills "${base}/.cursor/skills" "${smode}"
      if [[ -n "${WORKSPACE}" ]]; then
        sync_rule "${PLUGIN_SRC}/.cursor/rules/docs-studio.mdc" "${WORKSPACE}/.cursor/rules/docs-studio.mdc" "${smode}"
      fi
      echo "[cursor] ${smode}d '${PLUGIN}' in ${base}/.cursor"
      ;;

    vscode)
      local base="${WORKSPACE:-$(pwd)}"
      merge_json_path "${base}/.vscode/mcp.json" "servers" "${PLUGIN_SRC}/clients/vscode-mcp.json" "${mode}"
      echo "[vscode] ${smode}d '${PLUGIN}' in ${base}/.vscode/mcp.json"
      ;;

    gemini)
      if command -v gemini >/dev/null 2>&1; then
        if [[ "${UNINSTALL}" == "1" ]]; then
          gemini extensions uninstall "${PLUGIN}"
        else
          gemini extensions link "${PLUGIN_SRC}"
        fi
      else
        echo "[gemini] Link locally: gemini extensions link \"${PLUGIN_SRC}\""
      fi
      ;;

    zcode)
      if command -v zcode >/dev/null 2>&1 && [[ -z "${WORKSPACE}" ]]; then
        if [[ "${UNINSTALL}" == "1" ]]; then
          zcode plugins uninstall "${selector}"
          echo "[zcode] Uninstalled '${selector}'"
          return
        fi
        zcode plugins marketplace add "${REPO_ROOT}" || true
        zcode plugins install "${selector}" || zcode plugins update "${selector}"
        echo "[zcode] Installed native plugin '${selector}' (SKILL.md + remote OIDC MCP)."
        return
      fi
      local base="${WORKSPACE:-${HOME}}"
      local mcp_file="${HOME}/.zcode/cli/config.json"
      if [[ -n "${WORKSPACE}" ]]; then
        mcp_file="${WORKSPACE}/.zcode/config.json"
      fi
      merge_json_path "${mcp_file}" "mcp.servers" "${PLUGIN_SRC}/clients/zcode-mcp.json" "${mode}"
      sync_skills "${base}/.zcode/skills" "${smode}"
      echo "[zcode] ${smode}d '${PLUGIN}' in ${mcp_file}"
      ;;

    trae)
      local base="${WORKSPACE:-${HOME}}"
      merge_json_path "${base}/.trae/mcp.json" "mcpServers" "${PLUGIN_SRC}/clients/trae-mcp.json" "${mode}"
      sync_skills "${base}/.trae/skills" "${smode}"
      sync_rule "${agents_rule}" "${base}/.trae/rules/zkdx-docs-studio.md" "${smode}"
      echo "[trae] ${smode}d '${PLUGIN}' in ${base}/.trae"
      ;;

    qoder)
      local base="${WORKSPACE:-${HOME}}"
      merge_json_path "${base}/.qoder/mcp.json" "mcpServers" "${PLUGIN_SRC}/clients/qoder-mcp.json" "${mode}"
      sync_skills "${base}/.qoder/skills" "${smode}"
      sync_rule "${agents_rule}" "${base}/.qoder/rules/zkdx-docs-studio.md" "${smode}"
      echo "[qoder] ${smode}d '${PLUGIN}' in ${base}/.qoder"
      ;;

    qwen)
      if command -v qwen >/dev/null 2>&1; then
        if [[ "${UNINSTALL}" == "1" ]]; then
          qwen extensions uninstall "${PLUGIN}"
        else
          qwen extensions link "${PLUGIN_SRC}"
        fi
        return
      fi
      local base="${WORKSPACE:-${HOME}}"
      merge_json_path "${HOME}/.qwen/settings.json" "mcpServers" "${PLUGIN_SRC}/clients/qwen-settings.json" "${mode}"
      sync_skills "${base}/.qwen/skills" "${smode}"
      echo "[qwen] ${smode}d '${PLUGIN}' in ${HOME}/.qwen/settings.json"
      ;;

    codebuddy)
      local base="${WORKSPACE:-${HOME}}"
      merge_json_path "${base}/.codebuddy/mcp.json" "mcpServers" "${PLUGIN_SRC}/clients/codebuddy-mcp.json" "${mode}"
      sync_skills "${base}/.codebuddy/skills" "${smode}"
      sync_rule "${agents_rule}" "${base}/.codebuddy/rules/zkdx-docs-studio.md" "${smode}"
      echo "[codebuddy] ${smode}d '${PLUGIN}' in ${base}/.codebuddy"
      ;;

    kimi)
      local base="${WORKSPACE:-${HOME}}"
      merge_json_path "${base}/.kimi-code/mcp.json" "mcpServers" "${PLUGIN_SRC}/clients/kimi-mcp.json" "${mode}"
      sync_skills "${base}/.agents/skills" "${smode}"
      echo "[kimi] ${smode}d '${PLUGIN}' in ${base}/.kimi-code/mcp.json"
      ;;

    comate)
      local base="${WORKSPACE:-${HOME}}"
      merge_json_path "${base}/.comate/mcp.json" "mcpServers" "${PLUGIN_SRC}/clients/comate-mcp.json" "${mode}"
      sync_rule "${agents_rule}" "${base}/.comate/rules/zkdx-docs-studio.md" "${smode}"
      echo "[comate] ${smode}d '${PLUGIN}' in ${base}/.comate"
      ;;

    windsurf)
      local skills_dir="${HOME}/.codeium/windsurf/skills"
      if [[ -n "${WORKSPACE}" ]]; then
        skills_dir="${WORKSPACE}/.windsurf/skills"
      fi
      merge_json_path "${HOME}/.codeium/windsurf/mcp_config.json" "mcpServers" "${PLUGIN_SRC}/clients/windsurf-mcp.json" "${mode}"
      sync_skills "${skills_dir}" "${smode}"
      if [[ -n "${WORKSPACE}" ]]; then
        sync_rule "${PLUGIN_SRC}/.windsurf/rules/docs-studio.md" "${WORKSPACE}/.windsurf/rules/docs-studio.md" "${smode}"
      fi
      echo "[windsurf] ${smode}d '${PLUGIN}' in ${HOME}/.codeium/windsurf/mcp_config.json"
      ;;

    opencode)
      local cfg="${HOME}/.config/opencode/opencode.json"
      local skills_dir="${HOME}/.config/opencode/skills"
      if [[ -n "${WORKSPACE}" ]]; then
        cfg="${WORKSPACE}/opencode.json"
        skills_dir="${WORKSPACE}/.opencode/skills"
      fi
      merge_json_path "${cfg}" "mcp.servers" "${PLUGIN_SRC}/clients/opencode.json" "${mode}"
      sync_skills "${skills_dir}" "${smode}"
      echo "[opencode] ${smode}d '${PLUGIN}' in ${cfg}"
      ;;

    cline)
      local base="${WORKSPACE:-${HOME}}"
      merge_json_path "${HOME}/.cline/data/settings/cline_mcp_settings.json" "mcpServers" "${PLUGIN_SRC}/clients/cline-mcp.json" "${mode}"
      sync_skills "${base}/.cline/skills" "${smode}"
      if [[ -n "${WORKSPACE}" ]]; then
        sync_rule "${agents_rule}" "${WORKSPACE}/.clinerules/zkdx-docs-studio.md" "${smode}"
      fi
      echo "[cline] ${smode}d '${PLUGIN}' in ${HOME}/.cline/data/settings/cline_mcp_settings.json"
      ;;

    roo)
      local base="${WORKSPACE:-$(pwd)}"
      merge_json_path "${base}/.roo/mcp.json" "mcpServers" "${PLUGIN_SRC}/clients/roo-mcp.json" "${mode}"
      sync_skills "${base}/.roo/skills" "${smode}"
      sync_rule "${agents_rule}" "${base}/.roo/rules/zkdx-docs-studio.md" "${smode}"
      echo "[roo] ${smode}d '${PLUGIN}' in ${base}/.roo"
      ;;

    kiro)
      local base="${WORKSPACE:-${HOME}}"
      local dest="${base}/.kiro/powers/${PLUGIN}"
      if [[ "${UNINSTALL}" == "1" ]]; then
        rm -rf "${dest}"
        echo "[kiro] Removed Kiro Power: ${dest}"
        return
      fi
      rm -rf "${dest}"
      mkdir -p "${dest}"
      for item in POWER.md mcp.json skills rules assets README.md; do
        if [[ -e "${PLUGIN_SRC}/${item}" ]]; then
          cp -R "${PLUGIN_SRC}/${item}" "${dest}/"
        fi
      done
      echo "[kiro] Installed Kiro Power to ${dest}"
      ;;

    openclaw)
      local dest="${HOME}/.openclaw/plugins/${PLUGIN}"
      merge_json_path "${HOME}/.openclaw/openclaw.json" "mcp.servers" "${PLUGIN_SRC}/clients/openclaw-mcp.json" "${mode}"
      if [[ "${UNINSTALL}" == "1" ]]; then
        rm -rf "${dest}"
        echo "[openclaw] Removed '${PLUGIN}' from ${dest}"
        return
      fi
      rm -rf "${dest}"
      mkdir -p "${dest}"
      for item in openclaw.plugin.json skills rules assets README.md; do
        if [[ -e "${PLUGIN_SRC}/${item}" ]]; then
          cp -R "${PLUGIN_SRC}/${item}" "${dest}/"
        fi
      done
      echo "[openclaw] Installed plugin to ${dest} and merged MCP into ${HOME}/.openclaw/openclaw.json"
      ;;

    zed)
      merge_json_path "${HOME}/.config/zed/settings.json" "context_servers" "${PLUGIN_SRC}/clients/zed-settings.json" "${mode}"
      echo "[zed] ${smode}d '${PLUGIN}' in ${HOME}/.config/zed/settings.json"
      ;;

    goose)
      local goose_cfg="${HOME}/.config/goose/config.yaml"
      local m_start="# BEGIN zkdx-agent-plugins (${PLUGIN})"
      local m_end="# END zkdx-agent-plugins (${PLUGIN})"
      if [[ "${UNINSTALL}" == "1" ]]; then
        if [[ -f "${goose_cfg}" ]]; then
          node -e '
            const fs = require("fs");
            const [f, s, e] = process.argv.slice(1);
            const raw = fs.readFileSync(f, "utf8");
            const esc = (x) => x.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
            const out = raw.replace(new RegExp(`\\n?${esc(s)}[\\s\\S]*?${esc(e)}\\n?`, "g"), "\n");
            fs.writeFileSync(f, out, "utf8");
          ' "${goose_cfg}" "${m_start}" "${m_end}"
        fi
        echo "[goose] Removed '${PLUGIN}' from ${goose_cfg}"
        return
      fi
      mkdir -p "$(dirname "${goose_cfg}")"
      if [[ ! -f "${goose_cfg}" ]] || ! grep -Fq "zkdx_docs_studio:" "${goose_cfg}"; then
        if [[ -f "${goose_cfg}" ]] && grep -Eq '^extensions:[[:space:]]*$' "${goose_cfg}"; then
          cat >> "${goose_cfg}" <<EOF

${m_start}
  zkdx_docs_studio:
    name: "Chaos & Order Docs Studio (Beta)"
    type: streamable_http
    uri: "https://developers.sys-forge.com/studio/api/mcp"
    enabled: true
    timeout: 300
${m_end}
EOF
        else
          cat >> "${goose_cfg}" <<EOF

${m_start}
extensions:
  zkdx_docs_studio:
    name: "Chaos & Order Docs Studio (Beta)"
    type: streamable_http
    uri: "https://developers.sys-forge.com/studio/api/mcp"
    enabled: true
    timeout: 300
${m_end}
EOF
        fi
      fi
      echo "[goose] Configured streamable_http extension in ${goose_cfg}"
      ;;

    junie)
      local base="${WORKSPACE:-${HOME}}"
      sync_skills "${base}/.junie/skills" "${smode}"
      merge_json_path "${base}/.junie/mcp.json" "mcpServers" "${PLUGIN_SRC}/clients/jetbrains-mcp.json" "${mode}"
      echo "[junie] ${smode}d '${PLUGIN}' in ${base}/.junie"
      ;;

    *)
      echo "Unsupported target: ${platform}" >&2
      exit 1
      ;;
  esac
}

if [[ "${TARGET}" == "auto" ]]; then
  detected=()
  while IFS= read -r line; do
    if [[ -n "${line}" ]]; then
      detected+=("${line}")
    fi
  done < <(detect_targets)
  if [[ ${#detected[@]} -eq 0 ]]; then
    echo "[auto] No known AI agent platform directories/CLIs detected."
    echo "  Run with --target <platform> (e.g. antigravity, claude, codex, cursor, zcode, trae, opencode)."
    exit 0
  fi
  echo "[auto] Detected platform(s): ${detected[*]}"
  for p in "${detected[@]}"; do
    install_target "${p}"
  done
elif [[ "${TARGET}" == "all" ]]; then
  targets=(antigravity claude codex cursor gemini zcode trae qoder qwen codebuddy kimi comate windsurf opencode cline kiro openclaw zed goose junie)
  if [[ -n "${WORKSPACE}" ]]; then
    targets+=(vscode roo)
  fi
  for p in "${targets[@]}"; do
    install_target "${p}"
  done
else
  install_target "${TARGET}"
fi
