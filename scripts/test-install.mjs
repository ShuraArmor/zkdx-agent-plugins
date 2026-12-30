#!/usr/bin/env node
/**
 * Cross-platform sandbox integration test for scripts/install.ps1 (Windows) and
 * scripts/install.sh (Linux/macOS). Runs in a temporary HOME / APPDATA / WORKSPACE
 * without touching the host machine's real configuration files.
 */
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const REPO_ROOT = path.resolve(__dirname, '..');
const EXPECTED_URL = 'https://developers.sys-forge.com/studio/api/mcp';

const isWin = process.platform === 'win32';
const installScript = path.join(REPO_ROOT, 'scripts', isWin ? 'install.ps1' : 'install.sh');

function getDotPath(obj, dotPath) {
  return dotPath.split('.').reduce((cur, k) => (cur && typeof cur === 'object' ? cur[k] : undefined), obj);
}

function runInstaller(args, env) {
  if (isWin) {
    execFileSync('powershell.exe', ['-ExecutionPolicy', 'Bypass', '-File', installScript, ...args], {
      env,
      stdio: 'pipe',
    });
  } else {
    execFileSync('bash', [installScript, ...args], {
      env,
      stdio: 'pipe',
    });
  }
}

function main() {
  const tmpBase = fs.mkdtempSync(path.join(os.tmpdir(), 'zkdx-install-test-'));
  const fakeHome = path.join(tmpBase, 'home');
  const fakeAppData = path.join(tmpBase, 'appdata');
  const fakeWs = path.join(tmpBase, 'workspace');
  fs.mkdirSync(fakeHome, { recursive: true });
  fs.mkdirSync(fakeAppData, { recursive: true });
  fs.mkdirSync(fakeWs, { recursive: true });

  const env = isWin
    ? { ...process.env, USERPROFILE: fakeHome, APPDATA: fakeAppData }
    : { ...process.env, HOME: fakeHome };

  const cfgRoot = isWin ? fakeAppData : path.join(fakeHome, '.config');

  try {
    // 1. Test --target auto / -Target auto with a clean HOME (must not crash on empty array / mapfile / set -u)
    if (!isWin) {
      // On CI Linux (no AI CLIs installed in PATH), --target auto must exit 0 cleanly with empty HOME
      runInstaller(['--target', 'auto'], env);
    }

    // 2. Test both user-scope (no workspace — catches set -e bugs on empty WORKSPACE!) and workspace-scope targets
    const cases = [
      {
        name: 'antigravity',
        useWorkspace: false,
        files: [
          path.join(fakeHome, '.gemini', 'config', 'plugins', 'zkdx-docs-studio', 'plugin.json'),
          path.join(fakeHome, '.gemini', 'config', 'plugins', 'zkdx-docs-studio', 'mcp_config.json'),
          path.join(fakeHome, '.gemini', 'config', 'plugins', 'zkdx-docs-studio', 'rules', 'AGENTS.md'),
          path.join(fakeHome, '.gemini', 'config', 'plugins', 'zkdx-docs-studio', 'skills', 'docs-studio-authoring', 'SKILL.md'),
        ],
        jsonCheck: [path.join(fakeHome, '.gemini', 'config', 'plugins', 'zkdx-docs-studio', 'mcp_config.json'), 'mcpServers.api.url'],
      },
      {
        name: 'cursor',
        useWorkspace: false,
        files: [
          path.join(fakeHome, '.cursor', 'mcp.json'),
          path.join(fakeHome, '.cursor', 'skills', 'docs-studio-authoring', 'SKILL.md'),
        ],
        jsonCheck: [path.join(fakeHome, '.cursor', 'mcp.json'), 'mcpServers.zkdx-docs-studio.url'],
      },
      {
        name: 'cursor',
        useWorkspace: true,
        files: [
          path.join(fakeWs, '.cursor', 'mcp.json'),
          path.join(fakeWs, '.cursor', 'rules', 'docs-studio.mdc'),
          path.join(fakeWs, '.cursor', 'skills', 'docs-studio-authoring', 'SKILL.md'),
        ],
        jsonCheck: [path.join(fakeWs, '.cursor', 'mcp.json'), 'mcpServers.zkdx-docs-studio.url'],
      },
      {
        name: 'vscode',
        useWorkspace: true,
        files: [path.join(fakeWs, '.vscode', 'mcp.json')],
        jsonCheck: [path.join(fakeWs, '.vscode', 'mcp.json'), 'servers.zkdx-docs-studio.url'],
      },
      {
        name: 'zcode',
        useWorkspace: true,
        files: [
          path.join(fakeWs, '.zcode', 'config.json'),
          path.join(fakeWs, '.zcode', 'skills', 'docs-studio-authoring', 'SKILL.md'),
        ],
        jsonCheck: [path.join(fakeWs, '.zcode', 'config.json'), 'mcp.servers.zkdx-docs-studio.url'],
      },
      {
        name: 'trae',
        useWorkspace: true,
        files: [
          path.join(fakeWs, '.trae', 'mcp.json'),
          path.join(fakeWs, '.trae', 'rules', 'zkdx-docs-studio.md'),
          path.join(fakeWs, '.trae', 'skills', 'docs-studio-authoring', 'SKILL.md'),
        ],
        jsonCheck: [path.join(fakeWs, '.trae', 'mcp.json'), 'mcpServers.zkdx-docs-studio.url'],
      },
      {
        name: 'qoder',
        useWorkspace: true,
        files: [
          path.join(fakeWs, '.qoder', 'mcp.json'),
          path.join(fakeWs, '.qoder', 'rules', 'zkdx-docs-studio.md'),
          path.join(fakeWs, '.qoder', 'skills', 'docs-studio-authoring', 'SKILL.md'),
        ],
        jsonCheck: [path.join(fakeWs, '.qoder', 'mcp.json'), 'mcpServers.zkdx-docs-studio.url'],
      },
      {
        name: 'qwen',
        useWorkspace: false,
        files: [
          path.join(fakeHome, '.qwen', 'settings.json'),
          path.join(fakeHome, '.qwen', 'skills', 'docs-studio-authoring', 'SKILL.md'),
        ],
        jsonCheck: [path.join(fakeHome, '.qwen', 'settings.json'), 'mcpServers.zkdx-docs-studio.httpUrl'],
      },
      {
        name: 'codebuddy',
        useWorkspace: true,
        files: [
          path.join(fakeWs, '.codebuddy', 'mcp.json'),
          path.join(fakeWs, '.codebuddy', 'rules', 'zkdx-docs-studio.md'),
          path.join(fakeWs, '.codebuddy', 'skills', 'docs-studio-authoring', 'SKILL.md'),
        ],
        jsonCheck: [path.join(fakeWs, '.codebuddy', 'mcp.json'), 'mcpServers.zkdx-docs-studio.url'],
      },
      {
        name: 'kimi',
        useWorkspace: false,
        files: [
          path.join(fakeHome, '.kimi-code', 'mcp.json'),
          path.join(fakeHome, '.agents', 'skills', 'docs-studio-authoring', 'SKILL.md'),
        ],
        jsonCheck: [path.join(fakeHome, '.kimi-code', 'mcp.json'), 'mcpServers.zkdx-docs-studio.url'],
      },
      {
        name: 'comate',
        useWorkspace: true,
        files: [
          path.join(fakeWs, '.comate', 'mcp.json'),
          path.join(fakeWs, '.comate', 'rules', 'zkdx-docs-studio.md'),
        ],
        jsonCheck: [path.join(fakeWs, '.comate', 'mcp.json'), 'mcpServers.zkdx-docs-studio.url'],
      },
      {
        name: 'windsurf',
        useWorkspace: false,
        files: [
          path.join(fakeHome, '.codeium', 'windsurf', 'mcp_config.json'),
          path.join(fakeHome, '.codeium', 'windsurf', 'skills', 'docs-studio-authoring', 'SKILL.md'),
        ],
        jsonCheck: [path.join(fakeHome, '.codeium', 'windsurf', 'mcp_config.json'), 'mcpServers.zkdx-docs-studio.serverUrl'],
      },
      {
        name: 'windsurf',
        useWorkspace: true,
        files: [
          path.join(fakeHome, '.codeium', 'windsurf', 'mcp_config.json'),
          path.join(fakeWs, '.windsurf', 'rules', 'docs-studio.md'),
          path.join(fakeWs, '.windsurf', 'skills', 'docs-studio-authoring', 'SKILL.md'),
        ],
        jsonCheck: [path.join(fakeHome, '.codeium', 'windsurf', 'mcp_config.json'), 'mcpServers.zkdx-docs-studio.serverUrl'],
      },
      {
        name: 'opencode',
        useWorkspace: true,
        files: [
          path.join(fakeWs, 'opencode.json'),
          path.join(fakeWs, '.opencode', 'skills', 'docs-studio-authoring', 'SKILL.md'),
        ],
        jsonCheck: [path.join(fakeWs, 'opencode.json'), 'mcp.servers.zkdx-docs-studio.url'],
        extraCheck: () => {
          const j = JSON.parse(fs.readFileSync(path.join(fakeWs, 'opencode.json'), 'utf8'));
          assert.equal(j.mcp.servers['zkdx-docs-studio'].enabled, undefined, 'OpenCode v2 must not contain deprecated enabled key');
        },
      },
      {
        name: 'cline',
        useWorkspace: false,
        files: [
          path.join(fakeHome, '.cline', 'data', 'settings', 'cline_mcp_settings.json'),
          path.join(fakeHome, '.cline', 'skills', 'docs-studio-authoring', 'SKILL.md'),
        ],
        jsonCheck: [path.join(fakeHome, '.cline', 'data', 'settings', 'cline_mcp_settings.json'), 'mcpServers.zkdx-docs-studio.url'],
      },
      {
        name: 'roo',
        useWorkspace: true,
        files: [
          path.join(fakeWs, '.roo', 'mcp.json'),
          path.join(fakeWs, '.roo', 'rules', 'zkdx-docs-studio.md'),
          path.join(fakeWs, '.roo', 'skills', 'docs-studio-authoring', 'SKILL.md'),
        ],
        jsonCheck: [path.join(fakeWs, '.roo', 'mcp.json'), 'mcpServers.zkdx-docs-studio.url'],
      },
      {
        name: 'kiro',
        useWorkspace: false,
        files: [
          path.join(fakeHome, '.kiro', 'powers', 'zkdx-docs-studio', 'POWER.md'),
          path.join(fakeHome, '.kiro', 'powers', 'zkdx-docs-studio', 'mcp.json'),
        ],
        jsonCheck: [path.join(fakeHome, '.kiro', 'powers', 'zkdx-docs-studio', 'mcp.json'), 'mcpServers.zkdx-docs-studio.url'],
      },
      {
        name: 'openclaw',
        useWorkspace: false,
        files: [
          path.join(fakeHome, '.openclaw', 'plugins', 'zkdx-docs-studio', 'openclaw.plugin.json'),
          path.join(fakeHome, '.openclaw', 'openclaw.json'),
        ],
        jsonCheck: [path.join(fakeHome, '.openclaw', 'openclaw.json'), 'mcp.servers.zkdx-docs-studio.url'],
        extraCheck: () => {
          const j = JSON.parse(fs.readFileSync(path.join(fakeHome, '.openclaw', 'openclaw.json'), 'utf8'));
          assert.equal(j.mcp.servers['zkdx-docs-studio'].transport, 'streamable-http');
        },
      },
      {
        name: 'zed',
        useWorkspace: false,
        files: [path.join(cfgRoot, isWin ? 'Zed' : 'zed', 'settings.json')],
        jsonCheck: [path.join(cfgRoot, isWin ? 'Zed' : 'zed', 'settings.json'), 'context_servers.zkdx-docs-studio.url'],
      },
      {
        name: 'goose',
        useWorkspace: false,
        files: [path.join(cfgRoot, isWin ? path.join('Block', 'goose', 'config') : 'goose', 'config.yaml')],
        yamlCheck: path.join(cfgRoot, isWin ? path.join('Block', 'goose', 'config') : 'goose', 'config.yaml'),
      },
      {
        name: 'junie',
        useWorkspace: true,
        files: [
          path.join(fakeWs, '.junie', 'mcp.json'),
          path.join(fakeWs, '.junie', 'skills', 'docs-studio-authoring', 'SKILL.md'),
        ],
        jsonCheck: [path.join(fakeWs, '.junie', 'mcp.json'), 'mcpServers.zkdx-docs-studio.url'],
      },
    ];

    for (const c of cases) {
      const targetFlag = isWin ? ['-Target', c.name] : ['--target', c.name];
      const wsFlag = c.useWorkspace ? (isWin ? ['-Workspace', fakeWs] : ['--workspace', fakeWs]) : [];
      const uninstallFlag = isWin ? ['-Uninstall'] : ['--uninstall'];

      runInstaller([...targetFlag, ...wsFlag], env);
      for (const f of c.files) {
        assert.ok(fs.existsSync(f), `[${c.name}${c.useWorkspace ? ':ws' : ''}] missing file after install: ${f}`);
      }
      if (c.jsonCheck) {
        const [jf, dotPath] = c.jsonCheck;
        const parsed = JSON.parse(fs.readFileSync(jf, 'utf8'));
        assert.equal(getDotPath(parsed, dotPath), EXPECTED_URL, `[${c.name}] unexpected URL at ${dotPath}`);
      }
      if (c.yamlCheck) {
        const raw = fs.readFileSync(c.yamlCheck, 'utf8');
        assert.ok(raw.includes(EXPECTED_URL), `[${c.name}] missing MCP URL in YAML`);
      }
      if (c.extraCheck) c.extraCheck();

      runInstaller([...targetFlag, ...wsFlag, ...uninstallFlag], env);
      if (c.jsonCheck && fs.existsSync(c.jsonCheck[0])) {
        const after = JSON.parse(fs.readFileSync(c.jsonCheck[0], 'utf8'));
        assert.equal(getDotPath(after, c.jsonCheck[1]), undefined, `[${c.name}] entry remained after uninstall`);
      }
      if (c.yamlCheck) {
        const afterYaml = fs.readFileSync(c.yamlCheck, 'utf8');
        assert.ok(!afterYaml.includes('zkdx_docs_studio:'), `[${c.name}] YAML entry remained after uninstall`);
      }
    }

    console.log(
      `Install/Uninstall sandbox test PASSED (${cases.length}/${cases.length} cases on ${process.platform} using ${path.basename(installScript)}).`
    );
  } finally {
    fs.rmSync(tmpBase, { recursive: true, force: true });
  }
}

main();
