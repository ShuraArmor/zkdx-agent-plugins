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
      fields[currentKey] = kv[2].trim();
    } else if (currentKey && /^\s+/.test(line)) {
      fields[currentKey] = `${fields[currentKey]} ${line.trim()}`.trim();
    }
  }
  return fields;
}

function walkFiles(dir) {
  const out = [];
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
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

function validateMcpServerMap(mapObj, fileRel, scope, urlKeys = ['url', 'serverUrl', 'httpUrl']) {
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
  }
}

function validatePlugin(pluginDirName) {
  const pluginDir = path.join(PLUGINS_ROOT, pluginDirName);
  const scope = pluginDirName;
  const manifestVersions = [];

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

  // 2. Antigravity mcp_config.json
  const mcpConfigPath = path.join(pluginDir, 'mcp_config.json');
  if (fs.existsSync(mcpConfigPath)) {
    const mcpCfg = readJsonStrict(mcpConfigPath, scope);
    if (mcpCfg) {
      validateMcpServerMap(mcpCfg.mcpServers, 'mcp_config.json', scope, ['url', 'serverUrl']);
    }
  }

  // 3. Claude Code / Cursor shared .mcp.json
  const dotMcpPath = path.join(pluginDir, '.mcp.json');
  if (fs.existsSync(dotMcpPath)) {
    const dotMcp = readJsonStrict(dotMcpPath, scope);
    if (dotMcp) {
      validateMcpServerMap(dotMcp.mcpServers, '.mcp.json', scope, ['url']);
    }
  }

  // 4. Claude Code manifest (.claude-plugin/plugin.json)
  const claudeManifestPath = path.join(pluginDir, '.claude-plugin', 'plugin.json');
  if (fs.existsSync(claudeManifestPath)) {
    const claudeCfg = readJsonStrict(claudeManifestPath, scope);
    if (claudeCfg) {
      if (!claudeCfg.name || !claudeCfg.description) {
        fail(scope, `.claude-plugin/plugin.json must define "name" and "description"`);
      }
      if (claudeCfg.version) {
        manifestVersions.push({ file: '.claude-plugin/plugin.json', version: claudeCfg.version });
      }
    }
  }

  // 5. OpenAI Codex native plugin manifest (.codex-plugin/plugin.json)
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
      if (codexCfg.version) {
        manifestVersions.push({ file: '.codex-plugin/plugin.json', version: codexCfg.version });
      }
      for (const pathKey of ['skills', 'mcpServers', 'hooks', 'apps']) {
        if (codexCfg[pathKey] !== undefined) {
          if (typeof codexCfg[pathKey] !== 'string' || !codexCfg[pathKey].startsWith('./')) {
            fail(scope, `.codex-plugin/plugin.json "${pathKey}" must be a "./"-prefixed relative path`);
          } else {
            const targetAbs = path.resolve(pluginDir, codexCfg[pathKey]);
            if (!fs.existsSync(targetAbs)) {
              fail(scope, `.codex-plugin/plugin.json "${pathKey}" target missing: ${codexCfg[pathKey]}`);
            }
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

  // 5b. Cursor manifest (.cursor-plugin/plugin.json)
  const cursorManifestPath = path.join(pluginDir, '.cursor-plugin', 'plugin.json');
  if (fs.existsSync(cursorManifestPath)) {
    const cursorCfg = readJsonStrict(cursorManifestPath, scope);
    if (cursorCfg) {
      if (!cursorCfg.name || !cursorCfg.description) {
        fail(scope, `.cursor-plugin/plugin.json must define "name" and "description"`);
      }
      if (cursorCfg.version) {
        manifestVersions.push({ file: '.cursor-plugin/plugin.json', version: cursorCfg.version });
      }
    }
  }

  // 6. Gemini CLI manifest (gemini-extension.json)
  const geminiPath = path.join(pluginDir, 'gemini-extension.json');
  if (fs.existsSync(geminiPath)) {
    const geminiCfg = readJsonStrict(geminiPath, scope);
    if (geminiCfg) {
      if (!geminiCfg.name || !geminiCfg.version) {
        fail(scope, `gemini-extension.json must define "name" and "version"`);
      } else {
        manifestVersions.push({ file: 'gemini-extension.json', version: geminiCfg.version });
      }
      if (geminiCfg.contextFileName) {
        const ctxAbs = path.join(pluginDir, geminiCfg.contextFileName);
        if (!fs.existsSync(ctxAbs)) {
          fail(scope, `gemini-extension.json contextFileName missing: ${geminiCfg.contextFileName}`);
        }
      }
      if (geminiCfg.mcpServers) {
        validateMcpServerMap(geminiCfg.mcpServers, 'gemini-extension.json', scope, ['httpUrl', 'url']);
      }
    }
  }

  // 6b. Cross-platform version parity check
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

  // 7. Client snippets (Cursor, VS Code, Codex)
  const cursorSnippetPath = path.join(pluginDir, 'clients', 'cursor-mcp.json');
  if (fs.existsSync(cursorSnippetPath)) {
    const c = readJsonStrict(cursorSnippetPath, scope);
    if (c) validateMcpServerMap(c.mcpServers, 'clients/cursor-mcp.json', scope, ['url']);
  }

  const vscodeSnippetPath = path.join(pluginDir, 'clients', 'vscode-mcp.json');
  if (fs.existsSync(vscodeSnippetPath)) {
    const v = readJsonStrict(vscodeSnippetPath, scope);
    if (v) validateMcpServerMap(v.servers, 'clients/vscode-mcp.json', scope, ['url']);
  }

  const codexSnippetPath = path.join(pluginDir, 'clients', 'codex-config.toml');
  if (fs.existsSync(codexSnippetPath)) {
    const toml = fs.readFileSync(codexSnippetPath, 'utf8');
    if (!/\[mcp_servers\.[A-Za-z0-9_-]+\]/.test(toml) || !/url\s*=\s*"https:\/\//.test(toml)) {
      fail(scope, `clients/codex-config.toml must define [mcp_servers.<id>] with an https:// url`);
    }
  }

  // 8. Antigravity rules/AGENTS.md (MUST NOT contain YAML frontmatter)
  const rulesPath = path.join(pluginDir, 'rules', 'AGENTS.md');
  let rulesRequiresConfirmationToken = false;
  if (fs.existsSync(rulesPath)) {
    const rulesText = fs.readFileSync(rulesPath, 'utf8').replace(/\r\n/g, '\n');
    if (!rulesText.trim()) {
      fail(scope, `rules/AGENTS.md cannot be empty`);
    }
    if (rulesText.trimStart().startsWith('---\n')) {
      fail(scope, `rules/AGENTS.md must be plain markdown with NO YAML frontmatter`);
    }
    rulesRequiresConfirmationToken = rulesText.includes('confirmationToken');
  }

  // 9. Cursor .cursor/rules/*.mdc (MUST contain YAML frontmatter with description)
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
    }
  }

  // 10. Skills (skills/<skill>/SKILL.md)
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
    }
  }

  // 11. Secret hygiene scan across all files in plugin
  for (const absFile of walkFiles(pluginDir)) {
    const ext = path.extname(absFile).toLowerCase();
    if (['.png', '.jpg', '.jpeg', '.webp'].includes(ext)) continue;
    const text = fs.readFileSync(absFile, 'utf8');
    for (const pattern of SECRET_LEAK_PATTERNS) {
      if (pattern.test(text)) {
        fail(scope, `Potential secret literal detected in ${path.relative(REPO_ROOT, absFile)}`);
      }
    }
  }
}

function validateMarketplaces(pluginDirs) {
  const pluginSet = new Set(pluginDirs);

  // A. Claude Code Marketplace (.claude-plugin/marketplace.json)
  const claudeMarketPath = path.join(REPO_ROOT, '.claude-plugin', 'marketplace.json');
  if (fs.existsSync(claudeMarketPath)) {
    const scope = 'claude-marketplace';
    const m = readJsonStrict(claudeMarketPath, scope);
    if (m) {
      if (!m.name || !KEBAB_CASE_RE.test(m.name)) {
        fail(scope, `marketplace.json "name" must be lowercase kebab-case`);
      }
      if (!m.owner || typeof m.owner.name !== 'string' || !m.owner.name.trim()) {
        fail(scope, `marketplace.json must define "owner.name"`);
      }
      if (!Array.isArray(m.plugins) || m.plugins.length === 0) {
        fail(scope, `marketplace.json "plugins" must be a non-empty array`);
      } else {
        for (const entry of m.plugins) {
          if (!entry.name || !pluginSet.has(entry.name)) {
            fail(scope, `marketplace plugin "${entry.name}" does not match any plugins/<dir>`);
            continue;
          }
          if (typeof entry.source === 'string') {
            const srcAbs = path.resolve(REPO_ROOT, entry.source);
            if (!fs.existsSync(srcAbs)) {
              fail(scope, `marketplace plugin "${entry.name}" source missing: ${entry.source}`);
            }
          }
          const pluginManifest = readJsonStrict(
            path.join(PLUGINS_ROOT, entry.name, '.claude-plugin', 'plugin.json'),
            scope
          );
          if (pluginManifest && entry.version && pluginManifest.version && entry.version !== pluginManifest.version) {
            fail(
              scope,
              `marketplace version "${entry.version}" for "${entry.name}" differs from .claude-plugin/plugin.json "${pluginManifest.version}"`
            );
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
      if (!m.name || !KEBAB_CASE_RE.test(m.name)) {
        fail(scope, `.agents/plugins/marketplace.json "name" must be lowercase kebab-case`);
      }
      if (!m.interface || typeof m.interface.displayName !== 'string' || !m.interface.displayName.trim()) {
        fail(scope, `.agents/plugins/marketplace.json must define "interface.displayName"`);
      }
      if (!Array.isArray(m.plugins) || m.plugins.length === 0) {
        fail(scope, `.agents/plugins/marketplace.json "plugins" must be a non-empty array`);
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
            fail(scope, `Codex marketplace plugin "${entry.name}" has invalid policy.installation or policy.authentication`);
          }
          if (!entry.category || typeof entry.category !== 'string') {
            fail(scope, `Codex marketplace plugin "${entry.name}" must specify "category"`);
          }
        }
      }
    }
  }
}

function main() {
  if (!fs.existsSync(PLUGINS_ROOT)) {
    console.error(`Plugins directory not found: ${PLUGINS_ROOT}`);
    process.exit(1);
  }
  const pluginDirs = fs
    .readdirSync(PLUGINS_ROOT, { withFileTypes: true })
    .filter((d) => d.isDirectory())
    .map((d) => d.name);

  if (pluginDirs.length === 0) {
    console.error('No plugin directories found under plugins/');
    process.exit(1);
  }

  for (const dir of pluginDirs) {
    validatePlugin(dir);
  }
  validateMarketplaces(pluginDirs);

  if (warnings.length > 0) {
    console.log('\nWarnings:');
    for (const w of warnings) console.log(`  - ${w}`);
  }

  if (errors.length > 0) {
    console.error(`\nValidation FAILED (${errors.length} error(s)):`);
    for (const e of errors) console.error(`  - ${e}`);
    process.exit(1);
  }

  console.log(`Validation PASSED: ${pluginDirs.length} plugin(s) checked (${pluginDirs.join(', ')}).`);
}

main();
