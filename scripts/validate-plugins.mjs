#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const REPO_ROOT = path.resolve(__dirname, '..');
const PLUGINS_ROOT = path.join(REPO_ROOT, 'plugins');

// Strict allowlist from official https://antigravity.google/schemas/v1/plugin.json
const ANTIGRAVITY_ALLOWED_FIELDS = new Set([
  '$schema',
  'name',
  'displayName',
  'version',
  'description',
  'logo',
  'author',
  'homepage',
  'repository',
  'license',
  'keywords',
  'skills',
  'suggestedPrompts',
  'disabled',
  'extensions',
]);

// Official cursor/plugins marketplace entry strict allowlist
const CURSOR_MARKETPLACE_PLUGIN_KEYS = new Set(['name', 'source', 'description', 'minClientVersions']);

const VALID_LOGO_EXTS = new Set(['.png', '.svg', '.jpg', '.jpeg', '.webp']);
const KEBAB_CASE_RE = /^[a-z0-9]+(?:-[a-z0-9]+)*$/;
const SEMVER_RE = /^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?(?:\+[0-9A-Za-z.-]+)?$/;
const SECRET_LEAK_PATTERNS = [
  /zkdx_pat_[A-Za-z0-9_-]{8,}/,
  /zkdx_cfm_[A-Za-z0-9_-]{8,}/,
  /sk-[A-Za-z0-9]{20,}/,
  /Authorization:\s*Bearer\s+[A-Za-z0-9._-]{16,}/i,
];

const errors = [];
const warnings = [];

function fail(scope, msg) {
  errors.push(`[${scope}] ${msg}`);
}

function warn(scope, msg) {
  warnings.push(`[${scope}] ${msg}`);
}

function readJsonStrict(filePath, scope) {
  let raw;
  try {
    raw = fs.readFileSync(filePath, 'utf8');
  } catch {
    fail(scope, `Missing file: ${path.relative(REPO_ROOT, filePath)}`);
    return null;
  }
  try {
    return JSON.parse(raw);
  } catch (err) {
    fail(scope, `Invalid JSON in ${path.relative(REPO_ROOT, filePath)}: ${err.message}`);
    return null;
  }
}

function isValidHttpUrl(url) {
  if (typeof url !== 'string' || !url.trim()) return false;
  try {
    const u = new URL(url);
    if (u.protocol === 'https:') return true;
    if (u.protocol === 'http:' && (u.hostname === 'localhost' || u.hostname === '127.0.0.1')) return true;
    return false;
  } catch {
    return false;
  }
}

function parseFrontmatter(markdown) {
  const normalized = markdown.replace(/\r\n/g, '\n');
  if (!normalized.startsWith('---\n')) return null;
  const endIdx = normalized.indexOf('\n---\n', 4);
  if (endIdx === -1) return null;
  const yamlBlock = normalized.slice(4, endIdx);
  const fields = {};
  let currentKey = null;
  for (const line of yamlBlock.split('\n')) {
    const kv = line.match(/^([A-Za-z0-9_-]+):\s*(.*)$/);
    if (kv) {
      currentKey = kv[1];
      fields[currentKey] = kv[2].trim().replace(/^["']|["']$/g, '');
    } else if (currentKey && /^\s+/.test(line)) {
      fields[currentKey] = `${fields[currentKey]} ${line.trim()}`.trim();
    }
  }
  return fields;
}

function walkFiles(dir) {
  const out = [];
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    if (entry.name === '.git' || entry.name === 'node_modules') continue;
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      out.push(...walkFiles(full));
    } else if (entry.isFile()) {
      out.push(full);
    }
  }
  return out;
}

function validateSvgLogo(svgAbsPath, relLogo, scope) {
  const raw = fs.readFileSync(svgAbsPath, 'utf8');
  if (!/<svg\b[^>]*>/i.test(raw) || !/<\/svg>/i.test(raw)) {
    fail(scope, `Logo SVG "${relLogo}" is not a valid <svg> document`);
    return;
  }
  if (!/\bviewBox=["'][^"']+["']/i.test(raw)) {
    fail(scope, `Logo SVG "${relLogo}" must declare an explicit viewBox for crisp scaling`);
  }
  if (/<script\b|\bon[a-z]+\s*=|javascript:|<foreignObject\b/i.test(raw)) {
    fail(scope, `Logo SVG "${relLogo}" contains disallowed active script/handler/foreignObject content`);
  }
  if (/\b(?:href|xlink:href)=["']\s*https?:\/\//i.test(raw)) {
    fail(scope, `Logo SVG "${relLogo}" must be self-contained with no external http(s) hrefs`);
  }
}

function validateMcpServerMap(mapObj, fileRel, scope, urlKeys = ['url', 'serverUrl', 'httpUrl'], requiredType = null) {
  if (!mapObj || typeof mapObj !== 'object' || Array.isArray(mapObj)) {
    fail(scope, `${fileRel}: missing server map object`);
    return;
  }
  const names = Object.keys(mapObj);
  if (names.length === 0) {
    fail(scope, `${fileRel}: server map is empty`);
    return;
  }
  for (const serverName of names) {
    const cfg = mapObj[serverName];
    if (!cfg || typeof cfg !== 'object') {
      fail(scope, `${fileRel}: server "${serverName}" must be an object`);
      continue;
    }
    const foundUrlKey = urlKeys.find((k) => typeof cfg[k] === 'string');
    const hasStdio = typeof cfg.command === 'string' && cfg.command.trim().length > 0;
    if (!foundUrlKey && !hasStdio) {
      fail(scope, `${fileRel}: server "${serverName}" must declare one of [${urlKeys.join(', ')}] or stdio "command"`);
    }
    if (foundUrlKey && !isValidHttpUrl(cfg[foundUrlKey])) {
      fail(scope, `${fileRel}: server "${serverName}" has invalid URL (${foundUrlKey}=${cfg[foundUrlKey]})`);
    }
    if (requiredType && cfg.type !== requiredType) {
      fail(scope, `${fileRel}: server "${serverName}" must set type="${requiredType}" (got "${cfg.type}")`);
    }
  }
}

function validatePlugin(pluginDirName, rootPkgVersion) {
  const pluginDir = path.join(PLUGINS_ROOT, pluginDirName);
  const scope = pluginDirName;
  const manifestVersions = [];
  if (rootPkgVersion) {
    manifestVersions.push({ file: 'package.json', version: rootPkgVersion });
  }

  if (!KEBAB_CASE_RE.test(pluginDirName)) {
    fail(scope, `Plugin directory name "${pluginDirName}" must be lowercase kebab-case`);
  }

  // 1. Antigravity plugin.json
  const manifestPath = path.join(pluginDir, 'plugin.json');
  const manifest = readJsonStrict(manifestPath, scope);
  if (manifest) {
    for (const key of Object.keys(manifest)) {
      if (!ANTIGRAVITY_ALLOWED_FIELDS.has(key)) {
        fail(scope, `plugin.json contains unsupported top-level key "${key}" (Antigravity silently drops unknown keys)`);
      }
    }
    if (typeof manifest.name !== 'string' || !KEBAB_CASE_RE.test(manifest.name)) {
      fail(scope, `plugin.json "name" must be lowercase kebab-case`);
    } else if (manifest.name !== pluginDirName) {
      warn(scope, `plugin.json "name" (${manifest.name}) differs from directory name (${pluginDirName})`);
    }
    if (manifest.version !== undefined) {
      if (typeof manifest.version !== 'string' || !SEMVER_RE.test(manifest.version)) {
        fail(scope, `plugin.json "version" must be valid semver (got "${manifest.version}")`);
      } else {
        manifestVersions.push({ file: 'plugin.json', version: manifest.version });
      }
    }
    if (typeof manifest.description !== 'string' || manifest.description.trim().length < 10) {
      fail(scope, `plugin.json "description" must be a clear non-empty description`);
    }
    if (manifest.logo !== undefined) {
      if (typeof manifest.logo !== 'string' || path.isAbsolute(manifest.logo) || /^https?:\/\//i.test(manifest.logo)) {
        fail(scope, `plugin.json "logo" must be a relative local file path (got "${manifest.logo}")`);
      } else {
        const ext = path.extname(manifest.logo).toLowerCase();
        if (!VALID_LOGO_EXTS.has(ext)) {
          fail(scope, `plugin.json "logo" extension "${ext}" not allowed`);
        }
        const logoAbs = path.join(pluginDir, manifest.logo);
        if (!fs.existsSync(logoAbs)) {
          fail(scope, `plugin.json "logo" target missing on disk: ${manifest.logo}`);
        } else if (ext === '.svg') {
          validateSvgLogo(logoAbs, manifest.logo, scope);
        }
      }
    }
    if (manifest.homepage !== undefined && !isValidHttpUrl(manifest.homepage)) {
      fail(scope, `plugin.json "homepage" must be an https:// URL`);
    }
    if (manifest.author && typeof manifest.author === 'object' && manifest.author.url !== undefined) {
      if (!isValidHttpUrl(manifest.author.url)) {
        fail(scope, `plugin.json "author.url" must be an https:// URL`);
      }
    }
    if (manifest.suggestedPrompts !== undefined) {
      if (!Array.isArray(manifest.suggestedPrompts)) {
        fail(scope, `plugin.json "suggestedPrompts" must be an array`);
      } else {
        if (manifest.suggestedPrompts.length > 3) {
          fail(scope, `plugin.json "suggestedPrompts" has ${manifest.suggestedPrompts.length} items (Antigravity caps at 3)`);
        }
        for (const p of manifest.suggestedPrompts) {
          if (typeof p !== 'string' || !p.trim()) {
            fail(scope, `plugin.json "suggestedPrompts" contains an empty entry`);
          }
        }
      }
    }
  }

  // 2. MCP manifests (Antigravity mcp_config.json, shared .mcp.json, Agent Plugins 1.0 mcp.json)
  const mcpConfigPath = path.join(pluginDir, 'mcp_config.json');
  if (fs.existsSync(mcpConfigPath)) {
    const mcpCfg = readJsonStrict(mcpConfigPath, scope);
    if (mcpCfg) validateMcpServerMap(mcpCfg.mcpServers, 'mcp_config.json', scope, ['url', 'serverUrl']);
  }

  const dotMcpPath = path.join(pluginDir, '.mcp.json');
  if (fs.existsSync(dotMcpPath)) {
    const dotMcp = readJsonStrict(dotMcpPath, scope);
    if (dotMcp) validateMcpServerMap(dotMcp.mcpServers, '.mcp.json', scope, ['url']);
  }

  const portableMcpPath = path.join(pluginDir, 'mcp.json');
  if (fs.existsSync(portableMcpPath)) {
    const portableMcp = readJsonStrict(portableMcpPath, scope);
    if (portableMcp) validateMcpServerMap(portableMcp.mcpServers, 'mcp.json', scope, ['url'], 'streamable-http');
  }

  // 3. Claude Code manifest (.claude-plugin/plugin.json)
  const claudeManifestPath = path.join(pluginDir, '.claude-plugin', 'plugin.json');
  if (fs.existsSync(claudeManifestPath)) {
    const claudeCfg = readJsonStrict(claudeManifestPath, scope);
    if (claudeCfg) {
      if (!claudeCfg.name || !claudeCfg.description) {
        fail(scope, `.claude-plugin/plugin.json must define "name" and "description"`);
      }
      if (claudeCfg.version) manifestVersions.push({ file: '.claude-plugin/plugin.json', version: claudeCfg.version });
    }
  }

  // 4. OpenAI Codex native plugin manifest (.codex-plugin/plugin.json)
  const codexManifestPath = path.join(pluginDir, '.codex-plugin', 'plugin.json');
  if (fs.existsSync(codexManifestPath)) {
    const codexCfg = readJsonStrict(codexManifestPath, scope);
    if (codexCfg) {
      if (typeof codexCfg.name !== 'string' || codexCfg.name !== pluginDirName) {
        fail(scope, `.codex-plugin/plugin.json "name" must match folder "${pluginDirName}"`);
      }
      if (!codexCfg.description || typeof codexCfg.description !== 'string') {
        fail(scope, `.codex-plugin/plugin.json must define "description"`);
      }
      if (codexCfg.version) manifestVersions.push({ file: '.codex-plugin/plugin.json', version: codexCfg.version });
      for (const pathKey of ['skills', 'mcpServers', 'hooks', 'apps']) {
        if (codexCfg[pathKey] !== undefined) {
          if (typeof codexCfg[pathKey] !== 'string' || !codexCfg[pathKey].startsWith('./')) {
            fail(scope, `.codex-plugin/plugin.json "${pathKey}" must be a "./"-prefixed relative path`);
          } else if (!fs.existsSync(path.resolve(pluginDir, codexCfg[pathKey]))) {
            fail(scope, `.codex-plugin/plugin.json "${pathKey}" target missing: ${codexCfg[pathKey]}`);
          }
        }
      }
      if (!codexCfg.interface || typeof codexCfg.interface !== 'object') {
        fail(scope, `.codex-plugin/plugin.json must include an "interface" presentation object`);
      } else {
        const ui = codexCfg.interface;
        if (!ui.displayName || !ui.shortDescription) {
          fail(scope, `.codex-plugin/plugin.json interface requires "displayName" and "shortDescription"`);
        }
        for (const assetKey of ['logo', 'logoDark', 'composerIcon']) {
          if (ui[assetKey] !== undefined) {
            if (typeof ui[assetKey] !== 'string' || !ui[assetKey].startsWith('./')) {
              fail(scope, `.codex-plugin/plugin.json interface.${assetKey} must start with "./"`);
            } else if (!fs.existsSync(path.resolve(pluginDir, ui[assetKey]))) {
              fail(scope, `.codex-plugin/plugin.json interface.${assetKey} target missing: ${ui[assetKey]}`);
            }
          }
        }
        if (ui.defaultPrompt !== undefined) {
          if (!Array.isArray(ui.defaultPrompt) || ui.defaultPrompt.length > 3) {
            fail(scope, `.codex-plugin/plugin.json interface.defaultPrompt must be an array of at most 3 prompts`);
          } else {
            for (const p of ui.defaultPrompt) {
              if (typeof p !== 'string' || !p.trim() || p.length > 128) {
                fail(scope, `.codex-plugin/plugin.json interface.defaultPrompt entries must be 1..128 chars`);
              }
            }
          }
        }
      }
    }
  }

  // 5. Cursor / ZCode / Qoder native plugin manifests
  for (const relManifest of [
    '.cursor-plugin/plugin.json',
    '.zcode-plugin/plugin.json',
    '.qoder-plugin/plugin.json',
  ]) {
    const abs = path.join(pluginDir, relManifest);
    if (!fs.existsSync(abs)) continue;
    const cfg = readJsonStrict(abs, scope);
    if (!cfg) continue;
    if (!cfg.name || !cfg.description) {
      fail(scope, `${relManifest} must define "name" and "description"`);
    }
    if (cfg.version) manifestVersions.push({ file: relManifest, version: cfg.version });
    for (const refKey of ['rules', 'skills', 'mcpServers']) {
      if (typeof cfg[refKey] === 'string' && !fs.existsSync(path.resolve(pluginDir, cfg[refKey]))) {
        fail(scope, `${relManifest} "${refKey}" target missing: ${cfg[refKey]}`);
      }
    }
  }

  // 6. Gemini CLI & Qwen Code CLI extension manifests
  for (const extFile of ['gemini-extension.json', 'qwen-extension.json']) {
    const abs = path.join(pluginDir, extFile);
    if (!fs.existsSync(abs)) continue;
    const cfg = readJsonStrict(abs, scope);
    if (!cfg) continue;
    if (!cfg.name || !cfg.version) {
      fail(scope, `${extFile} must define "name" and "version"`);
    } else {
      manifestVersions.push({ file: extFile, version: cfg.version });
    }
    if (cfg.contextFileName && !fs.existsSync(path.join(pluginDir, cfg.contextFileName))) {
      fail(scope, `${extFile} contextFileName missing: ${cfg.contextFileName}`);
    }
    if (Array.isArray(cfg.skills)) {
      for (const s of cfg.skills) {
        if (!fs.existsSync(path.join(pluginDir, s, 'SKILL.md'))) {
          fail(scope, `${extFile} skill path missing SKILL.md: ${s}`);
        }
      }
    }
    if (cfg.mcpServers) {
      validateMcpServerMap(cfg.mcpServers, extFile, scope, ['httpUrl', 'url']);
    }
  }

  // 7. OpenClaw native plugin manifest (openclaw.plugin.json)
  const openclawPath = path.join(pluginDir, 'openclaw.plugin.json');
  if (fs.existsSync(openclawPath)) {
    const cfg = readJsonStrict(openclawPath, scope);
    if (cfg) {
      if (!cfg.id || !cfg.name || !cfg.version || !cfg.description) {
        fail(scope, `openclaw.plugin.json must define "id", "name", "version", and "description"`);
      } else {
        manifestVersions.push({ file: 'openclaw.plugin.json', version: cfg.version });
      }
      if (!cfg.configSchema || cfg.configSchema.type !== 'object') {
        fail(scope, `openclaw.plugin.json must define an object "configSchema"`);
      }
      if (cfg.mcpServers) validateMcpServerMap(cfg.mcpServers, 'openclaw.plugin.json', scope, ['url']);
    }
  }

  // 8. Kiro Power manifest (POWER.md)
  const powerPath = path.join(pluginDir, 'POWER.md');
  let powerText = '';
  if (fs.existsSync(powerPath)) {
    powerText = fs.readFileSync(powerPath, 'utf8');
    const fm = parseFrontmatter(powerText);
    if (!fm || fm.name !== pluginDirName || !fm.description || !fm.keywords) {
      fail(scope, `POWER.md must include YAML frontmatter with name="${pluginDirName}", description, and keywords`);
    }
    if (fm && fm.version) {
      manifestVersions.push({ file: 'POWER.md', version: fm.version });
    }
  }

  // 9. Cross-platform version parity across ALL manifests
  if (manifestVersions.length > 1) {
    const baseVer = manifestVersions[0].version;
    for (const entry of manifestVersions.slice(1)) {
      if (entry.version !== baseVer) {
        fail(
          scope,
          `Version drift: ${entry.file} has "${entry.version}" while ${manifestVersions[0].file} has "${baseVer}"`
        );
      }
    }
  }

  // 10. Client configuration templates (20+ platforms)
  const jsonClientChecks = [
    { file: 'clients/cursor-mcp.json', path: ['mcpServers'], urlKeys: ['url'] },
    { file: 'clients/vscode-mcp.json', path: ['servers'], urlKeys: ['url'], requiredType: 'http' },
    { file: 'clients/zcode-mcp.json', path: ['mcp', 'servers'], urlKeys: ['url'], requiredType: 'streamable-http' },
    { file: 'clients/trae-mcp.json', path: ['mcpServers'], urlKeys: ['url'] },
    { file: 'clients/qoder-mcp.json', path: ['mcpServers'], urlKeys: ['url'] },
    { file: 'clients/qwen-settings.json', path: ['mcpServers'], urlKeys: ['httpUrl'] },
    { file: 'clients/codebuddy-mcp.json', path: ['mcpServers'], urlKeys: ['url'], requiredType: 'http' },
    { file: 'clients/kimi-mcp.json', path: ['mcpServers'], urlKeys: ['url'], requiredType: 'http' },
    { file: 'clients/comate-mcp.json', path: ['mcpServers'], urlKeys: ['url'], requiredType: 'http' },
    { file: 'clients/windsurf-mcp.json', path: ['mcpServers'], urlKeys: ['serverUrl'] },
    { file: 'clients/opencode.json', path: ['mcp', 'servers'], urlKeys: ['url'], requiredType: 'remote', disallowedKeys: ['enabled'] },
    { file: 'clients/cline-mcp.json', path: ['mcpServers'], urlKeys: ['url'], requiredType: 'streamableHttp' },
    { file: 'clients/roo-mcp.json', path: ['mcpServers'], urlKeys: ['url'], requiredType: 'streamable-http' },
    { file: 'clients/openclaw-mcp.json', path: ['mcp', 'servers'], urlKeys: ['url'], requiredTransport: 'streamable-http' },
    { file: 'clients/zed-settings.json', path: ['context_servers'], urlKeys: ['url'] },
    { file: 'clients/jetbrains-mcp.json', path: ['mcpServers'], urlKeys: ['url'], requiredType: 'http' },
  ];
  for (const chk of jsonClientChecks) {
    const abs = path.join(pluginDir, chk.file);
    if (!fs.existsSync(abs)) {
      fail(scope, `Missing client template: ${chk.file}`);
      continue;
    }
    const obj = readJsonStrict(abs, scope);
    if (!obj) continue;
    let mapObj = obj;
    for (const seg of chk.path) mapObj = mapObj && mapObj[seg];
    validateMcpServerMap(mapObj, chk.file, scope, chk.urlKeys, chk.requiredType || null);
    if (mapObj && typeof mapObj === 'object') {
      for (const [srvName, cfg] of Object.entries(mapObj)) {
        if (!cfg || typeof cfg !== 'object') continue;
        if (chk.requiredTransport && cfg.transport !== chk.requiredTransport) {
          fail(scope, `${chk.file}: server "${srvName}" must set transport="${chk.requiredTransport}" (got "${cfg.transport}")`);
        }
        if (Array.isArray(chk.disallowedKeys)) {
          for (const badKey of chk.disallowedKeys) {
            if (Object.prototype.hasOwnProperty.call(cfg, badKey)) {
              fail(scope, `${chk.file}: server "${srvName}" contains disallowed/deprecated key "${badKey}"`);
            }
          }
        }
      }
    }
  }

  const codexSnippetPath = path.join(pluginDir, 'clients', 'codex-config.toml');
  if (fs.existsSync(codexSnippetPath)) {
    const toml = fs.readFileSync(codexSnippetPath, 'utf8');
    if (!/\[mcp_servers\.[A-Za-z0-9_-]+\]/.test(toml) || !/url\s*=\s*"https:\/\//.test(toml)) {
      fail(scope, `clients/codex-config.toml must define [mcp_servers.<id>] with an https:// url`);
    }
  }

  const gooseSnippetPath = path.join(pluginDir, 'clients', 'goose-config.yaml');
  if (!fs.existsSync(gooseSnippetPath)) {
    fail(scope, `Missing client template: clients/goose-config.yaml`);
  } else {
    const yaml = fs.readFileSync(gooseSnippetPath, 'utf8');
    if (!/type:\s*streamable_http/.test(yaml) || !/uri:\s*"https:\/\//.test(yaml)) {
      fail(scope, `clients/goose-config.yaml must define type: streamable_http and an https:// uri`);
    }
  }

  // 11. Rules parity & format checks
  const rulesPath = path.join(pluginDir, 'rules', 'AGENTS.md');
  let rulesRequiresConfirmationToken = false;
  if (fs.existsSync(rulesPath)) {
    const rulesText = fs.readFileSync(rulesPath, 'utf8').replace(/\r\n/g, '\n');
    if (!rulesText.trim()) fail(scope, `rules/AGENTS.md cannot be empty`);
    if (rulesText.trimStart().startsWith('---\n')) {
      fail(scope, `rules/AGENTS.md must be plain markdown with NO YAML frontmatter`);
    }
    rulesRequiresConfirmationToken = rulesText.includes('confirmationToken');
  }

  if (rulesRequiresConfirmationToken && powerText && !powerText.includes('confirmationToken')) {
    fail(scope, `POWER.md is out of sync with rules/AGENTS.md (missing confirmationToken guardrail)`);
  }
  if (powerText && !powerText.includes('owner')) {
    fail(scope, `POWER.md is out of sync with rules/AGENTS.md (missing 3-tier owner/admin/editor RBAC rule)`);
  }

  const cursorRulesDir = path.join(pluginDir, '.cursor', 'rules');
  if (fs.existsSync(cursorRulesDir)) {
    for (const file of fs.readdirSync(cursorRulesDir)) {
      if (!file.endsWith('.mdc')) continue;
      const mdcText = fs.readFileSync(path.join(cursorRulesDir, file), 'utf8');
      const fm = parseFrontmatter(mdcText);
      if (!fm || !fm.description) {
        fail(scope, `.cursor/rules/${file} must include YAML frontmatter with "description"`);
      }
      if (rulesRequiresConfirmationToken && !mdcText.includes('confirmationToken')) {
        fail(scope, `.cursor/rules/${file} is out of sync with rules/AGENTS.md (missing confirmationToken guardrail)`);
      }
      if (!mdcText.includes('owner')) {
        fail(scope, `.cursor/rules/${file} is out of sync with rules/AGENTS.md (missing 3-tier RBAC rule)`);
      }
    }
  }

  const windsurfRulesDir = path.join(pluginDir, '.windsurf', 'rules');
  if (fs.existsSync(windsurfRulesDir)) {
    for (const file of fs.readdirSync(windsurfRulesDir)) {
      if (!file.endsWith('.md')) continue;
      const wsText = fs.readFileSync(path.join(windsurfRulesDir, file), 'utf8');
      const fm = parseFrontmatter(wsText);
      if (!fm || !fm.trigger || !fm.description) {
        fail(scope, `.windsurf/rules/${file} must include YAML frontmatter with "trigger" and "description"`);
      }
      if (rulesRequiresConfirmationToken && !wsText.includes('confirmationToken')) {
        fail(scope, `.windsurf/rules/${file} is out of sync with rules/AGENTS.md (missing confirmationToken guardrail)`);
      }
      if (!wsText.includes('owner')) {
        fail(scope, `.windsurf/rules/${file} is out of sync with rules/AGENTS.md (missing 3-tier RBAC rule)`);
      }
    }
  }

  const zcodeRulePath = path.join(pluginDir, '.zcode', 'rules.md');
  if (fs.existsSync(zcodeRulePath)) {
    const zText = fs.readFileSync(zcodeRulePath, 'utf8');
    if (rulesRequiresConfirmationToken && !zText.includes('confirmationToken')) {
      fail(scope, `.zcode/rules.md is out of sync with rules/AGENTS.md (missing confirmationToken guardrail)`);
    }
    if (!zText.includes('owner')) {
      fail(scope, `.zcode/rules.md is out of sync with rules/AGENTS.md (missing 3-tier RBAC rule)`);
    }
  }

  // 12. Skills & Open Agent Skills root mirror check
  const skillsDir = path.join(pluginDir, 'skills');
  if (fs.existsSync(skillsDir)) {
    for (const entry of fs.readdirSync(skillsDir, { withFileTypes: true })) {
      if (!entry.isDirectory()) continue;
      const skillFile = path.join(skillsDir, entry.name, 'SKILL.md');
      if (!fs.existsSync(skillFile)) {
        fail(scope, `skills/${entry.name}/ is missing SKILL.md`);
        continue;
      }
      const skillText = fs.readFileSync(skillFile, 'utf8');
      const fm = parseFrontmatter(skillText);
      if (!fm) {
        fail(scope, `skills/${entry.name}/SKILL.md is missing valid YAML frontmatter`);
        continue;
      }
      if (fm.name !== entry.name) {
        fail(scope, `skills/${entry.name}/SKILL.md frontmatter name "${fm.name}" does not match folder "${entry.name}"`);
      }
      if (!fm.description || fm.description === '>-' || fm.description.length < 15) {
        fail(scope, `skills/${entry.name}/SKILL.md frontmatter description is missing or too short`);
      }
      if (rulesRequiresConfirmationToken && !skillText.includes('confirmationToken')) {
        fail(scope, `skills/${entry.name}/SKILL.md is out of sync with rules/AGENTS.md (missing confirmationToken workflow)`);
      }
      const openaiYamlPath = path.join(skillsDir, entry.name, 'agents', 'openai.yaml');
      if (fs.existsSync(openaiYamlPath)) {
        const yamlText = fs.readFileSync(openaiYamlPath, 'utf8');
        if (!/display_name\s*:/.test(yamlText) || !/short_description\s*:/.test(yamlText)) {
          fail(scope, `skills/${entry.name}/agents/openai.yaml must define display_name and short_description`);
        }
      }
      // Verify repo-root skills/<skill>/SKILL.md mirror (used by `npx skills add`) stays identical
      const rootMirror = path.join(REPO_ROOT, 'skills', entry.name, 'SKILL.md');
      if (fs.existsSync(rootMirror)) {
        const mirrorText = fs.readFileSync(rootMirror, 'utf8').replace(/\r\n/g, '\n');
        if (mirrorText !== skillText.replace(/\r\n/g, '\n')) {
          fail(scope, `Root skills/${entry.name}/SKILL.md drifted from plugins/${pluginDirName}/skills/${entry.name}/SKILL.md`);
        }
      }
    }
  }
}

function validateMarketplaces(pluginDirs, rootPkgVersion) {
  const pluginSet = new Set(pluginDirs);

  // A. Claude Code Marketplace (.claude-plugin/marketplace.json)
  const claudeMarketPath = path.join(REPO_ROOT, '.claude-plugin', 'marketplace.json');
  if (fs.existsSync(claudeMarketPath)) {
    const scope = 'claude-marketplace';
    const m = readJsonStrict(claudeMarketPath, scope);
    if (m) {
      if (!m.name || !KEBAB_CASE_RE.test(m.name)) fail(scope, `marketplace.json "name" must be lowercase kebab-case`);
      if (!m.owner || typeof m.owner.name !== 'string' || !m.owner.name.trim()) fail(scope, `marketplace.json must define "owner.name"`);
      if (m.metadata && m.metadata.version && rootPkgVersion && m.metadata.version !== rootPkgVersion) {
        fail(scope, `metadata.version "${m.metadata.version}" differs from package.json "${rootPkgVersion}"`);
      }
      if (!Array.isArray(m.plugins) || m.plugins.length === 0) {
        fail(scope, `marketplace.json "plugins" must be a non-empty array`);
      } else {
        for (const entry of m.plugins) {
          if (!entry.name || !pluginSet.has(entry.name)) {
            fail(scope, `marketplace plugin "${entry.name}" does not match any plugins/<dir>`);
            continue;
          }
          if (typeof entry.source === 'string' && !fs.existsSync(path.resolve(REPO_ROOT, entry.source))) {
            fail(scope, `marketplace plugin "${entry.name}" source missing: ${entry.source}`);
          }
          const pluginManifest = readJsonStrict(path.join(PLUGINS_ROOT, entry.name, '.claude-plugin', 'plugin.json'), scope);
          if (pluginManifest && entry.version && pluginManifest.version && entry.version !== pluginManifest.version) {
            fail(scope, `marketplace version "${entry.version}" differs from .claude-plugin/plugin.json "${pluginManifest.version}"`);
          }
        }
      }
    }
  }

  // B. OpenAI Codex Marketplace (.agents/plugins/marketplace.json)
  const codexMarketPath = path.join(REPO_ROOT, '.agents', 'plugins', 'marketplace.json');
  if (fs.existsSync(codexMarketPath)) {
    const scope = 'codex-marketplace';
    const m = readJsonStrict(codexMarketPath, scope);
    if (m) {
      if (!m.name || !KEBAB_CASE_RE.test(m.name)) fail(scope, `marketplace "name" must be lowercase kebab-case`);
      if (!m.interface || typeof m.interface.displayName !== 'string' || !m.interface.displayName.trim()) {
        fail(scope, `marketplace must define "interface.displayName"`);
      }
      if (!Array.isArray(m.plugins) || m.plugins.length === 0) {
        fail(scope, `marketplace "plugins" must be a non-empty array`);
      } else {
        const validInstall = new Set(['NOT_AVAILABLE', 'AVAILABLE', 'INSTALLED_BY_DEFAULT']);
        const validAuth = new Set(['ON_INSTALL', 'ON_USE']);
        for (const entry of m.plugins) {
          if (!entry.name || !pluginSet.has(entry.name)) {
            fail(scope, `Codex marketplace plugin "${entry.name}" does not match any plugins/<dir>`);
            continue;
          }
          if (!entry.source || entry.source.source !== 'local' || typeof entry.source.path !== 'string' || !entry.source.path.startsWith('./')) {
            fail(scope, `Codex marketplace plugin "${entry.name}" must use { source: "local", path: "./plugins/..." }`);
          } else if (!fs.existsSync(path.resolve(REPO_ROOT, entry.source.path))) {
            fail(scope, `Codex marketplace plugin "${entry.name}" path missing: ${entry.source.path}`);
          }
          if (!entry.policy || !validInstall.has(entry.policy.installation) || !validAuth.has(entry.policy.authentication)) {
            fail(scope, `Codex marketplace plugin "${entry.name}" has invalid policy`);
          }
          if (!entry.category || typeof entry.category !== 'string') {
            fail(scope, `Codex marketplace plugin "${entry.name}" must specify "category"`);
          }
        }
      }
    }
  }

  // C. Cursor Marketplace (.cursor-plugin/marketplace.json — strict additionalProperties: false on plugins[])
  const cursorMarketPath = path.join(REPO_ROOT, '.cursor-plugin', 'marketplace.json');
  if (!fs.existsSync(cursorMarketPath)) {
    fail('cursor-marketplace', `Missing .cursor-plugin/marketplace.json`);
  } else {
    const scope = 'cursor-marketplace';
    const m = readJsonStrict(cursorMarketPath, scope);
    if (m) {
      if (!m.name || !KEBAB_CASE_RE.test(m.name)) fail(scope, `"name" must be lowercase kebab-case`);
      if (!Array.isArray(m.plugins) || m.plugins.length === 0) {
        fail(scope, `"plugins" must be a non-empty array`);
      } else {
        for (const entry of m.plugins) {
          for (const k of Object.keys(entry)) {
            if (!CURSOR_MARKETPLACE_PLUGIN_KEYS.has(k)) {
              fail(scope, `plugins[] entry "${entry.name}" contains disallowed Cursor marketplace key "${k}"`);
            }
          }
          if (!entry.name || !pluginSet.has(entry.name)) {
            fail(scope, `plugin "${entry.name}" does not match any plugins/<dir>`);
          }
          if (typeof entry.source !== 'string' || !fs.existsSync(path.resolve(REPO_ROOT, entry.source))) {
            fail(scope, `plugin "${entry.name}" source missing: ${entry.source}`);
          }
        }
      }
    }
  }

  // D. VS Code / GitHub Copilot Marketplace (.github/plugin/marketplace.json)
  const copilotMarketPath = path.join(REPO_ROOT, '.github', 'plugin', 'marketplace.json');
  if (!fs.existsSync(copilotMarketPath)) {
    fail('copilot-marketplace', `Missing .github/plugin/marketplace.json`);
  } else {
    const scope = 'copilot-marketplace';
    const m = readJsonStrict(copilotMarketPath, scope);
    if (m) {
      if (!m.name || !KEBAB_CASE_RE.test(m.name)) fail(scope, `"name" must be lowercase kebab-case`);
      if (!m.owner || typeof m.owner.name !== 'string') fail(scope, `must define "owner.name"`);
      if (!Array.isArray(m.plugins) || m.plugins.length === 0) {
        fail(scope, `"plugins" must be a non-empty array`);
      } else {
        for (const entry of m.plugins) {
          if (!entry.name || !pluginSet.has(entry.name)) {
            fail(scope, `plugin "${entry.name}" does not match any plugins/<dir>`);
          }
          if (typeof entry.source !== 'string' || !fs.existsSync(path.resolve(REPO_ROOT, entry.source))) {
            fail(scope, `plugin "${entry.name}" source missing: ${entry.source}`);
          }
          if (entry.version && rootPkgVersion && entry.version !== rootPkgVersion) {
            fail(scope, `plugin "${entry.name}" version "${entry.version}" differs from package.json "${rootPkgVersion}"`);
          }
        }
      }
    }
  }
}

function scanRepoSecrets() {
  for (const absFile of walkFiles(REPO_ROOT)) {
    const ext = path.extname(absFile).toLowerCase();
    if (['.png', '.jpg', '.jpeg', '.webp'].includes(ext)) continue;
    const text = fs.readFileSync(absFile, 'utf8');
    for (const pattern of SECRET_LEAK_PATTERNS) {
      if (pattern.test(text)) {
        fail('secrets', `Potential secret literal detected in ${path.relative(REPO_ROOT, absFile)}`);
      }
    }
  }
}

function main() {
  if (!fs.existsSync(PLUGINS_ROOT)) {
    console.error(`Plugins directory not found: ${PLUGINS_ROOT}`);
    process.exit(1);
  }
  const rootPkg = readJsonStrict(path.join(REPO_ROOT, 'package.json'), 'root');
  const rootPkgVersion = rootPkg && typeof rootPkg.version === 'string' ? rootPkg.version : null;

  const pluginDirs = fs
    .readdirSync(PLUGINS_ROOT, { withFileTypes: true })
    .filter((d) => d.isDirectory())
    .map((d) => d.name);

  if (pluginDirs.length === 0) {
    console.error('No plugin directories found under plugins/');
    process.exit(1);
  }

  for (const dir of pluginDirs) {
    validatePlugin(dir, rootPkgVersion);
  }
  validateMarketplaces(pluginDirs, rootPkgVersion);
  scanRepoSecrets();

  if (warnings.length > 0) {
    console.log('\nWarnings:');
    for (const w of warnings) console.log(`  - ${w}`);
  }

  if (errors.length > 0) {
    console.error(`\nValidation FAILED (${errors.length} error(s)):`);
    for (const e of errors) console.error(`  - ${e}`);
    process.exit(1);
  }

  console.log(
    `Validation PASSED: ${pluginDirs.length} plugin(s) checked (${pluginDirs.join(', ')}), 4 native marketplaces + 20+ platform adapters verified.`
  );
}

main();
