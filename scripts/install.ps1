<#
.SYNOPSIS
  Install or uninstall Chaos & Order (沌序科技) AI agent plugins across 20+ mainstream platforms.

.DESCRIPTION
  Supported targets:
    auto, all,
    antigravity, claude, codex, cursor, vscode, gemini,
    zcode, trae, qoder, qwen, codebuddy, kimi, comate,
    windsurf, opencode, cline, roo, kiro, openclaw, zed, goose, junie

  -Target auto detects platforms installed on this machine and installs ONLY for those.
  For Antigravity, stages ONLY the clean native bundle into
  %USERPROFILE%\.gemini\config\plugins\<Plugin>\ and NEVER modifies config.json.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target auto
  powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target zcode
  powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target cursor -Workspace D:\my-project
  powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target antigravity -Uninstall
#>
[CmdletBinding()]
param(
  [ValidateSet(
    'auto', 'all',
    'antigravity', 'claude', 'codex', 'cursor', 'vscode', 'gemini',
    'zcode', 'trae', 'qoder', 'qwen', 'codebuddy', 'kimi', 'comate',
    'windsurf', 'opencode', 'cline', 'roo', 'kiro', 'openclaw', 'zed', 'goose', 'junie'
  )]
  [string]$Target = 'auto',

  [string]$Plugin = 'zkdx-docs-studio',

  [string]$Workspace = '',

  [switch]$Uninstall
)

$ErrorActionPreference = 'Stop'

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$PluginSrc = Join-Path $RepoRoot ("plugins\" + $Plugin)

if (-not (Test-Path $PluginSrc)) {
  throw "Plugin not found: $PluginSrc"
}

$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Copy-ItemIfPresent {
  param([string]$SourcePath, [string]$DestRoot)
  if (Test-Path $SourcePath) {
    Copy-Item -Path $SourcePath -Destination $DestRoot -Recurse -Force
  }
}

function Sync-PluginSkills {
  param([string]$SkillsDestRoot, [switch]$Remove)
  $skillsSrc = Join-Path $PluginSrc 'skills'
  if (-not (Test-Path $skillsSrc)) { return }
  $skillDirs = Get-ChildItem -Path $skillsSrc -Directory
  if ($Remove) {
    foreach ($d in $skillDirs) {
      $dst = Join-Path $SkillsDestRoot $d.Name
      if (Test-Path $dst) { Remove-Item -Path $dst -Recurse -Force }
    }
    return
  }
  if (-not (Test-Path $SkillsDestRoot)) {
    New-Item -ItemType Directory -Path $SkillsDestRoot -Force | Out-Null
  }
  foreach ($d in $skillDirs) {
    $dst = Join-Path $SkillsDestRoot $d.Name
    if (Test-Path $dst) { Remove-Item -Path $dst -Recurse -Force }
    Copy-Item -Path $d.FullName -Destination $dst -Recurse -Force
  }
}

function Sync-RuleFile {
  param([string]$SourceFile, [string]$DestFile, [switch]$Remove)
  if ($Remove) {
    if (Test-Path $DestFile) { Remove-Item -Path $DestFile -Force }
    return
  }
  if (-not (Test-Path $SourceFile)) { return }
  $parent = Split-Path -Parent $DestFile
  if (-not (Test-Path $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
  Copy-Item -Path $SourceFile -Destination $DestFile -Force
}

function Merge-JsonPathMap {
  param(
    [string]$TargetFile,
    [string[]]$KeyPath,
    [string]$SnippetFile,
    [switch]$Remove
  )
  $snippet = Get-Content -Raw -Encoding UTF8 $SnippetFile | ConvertFrom-Json
  $entries = $snippet
  foreach ($seg in $KeyPath) {
    if ($null -eq $entries -or -not ($entries.PSObject.Properties.Name -contains $seg)) {
      throw "Snippet $SnippetFile does not contain path '$($KeyPath -join '.')'"
    }
    $entries = $entries.$seg
  }

  if ($Remove) {
    if (-not (Test-Path $TargetFile)) { return }
    $raw = Get-Content -Raw -Encoding UTF8 $TargetFile
    if (-not $raw -or -not $raw.Trim()) { return }
    $doc = $raw | ConvertFrom-Json
    $node = $doc
    foreach ($seg in $KeyPath) {
      if ($null -eq $node -or -not ($node.PSObject.Properties.Name -contains $seg)) { return }
      $node = $node.$seg
    }
    foreach ($prop in $entries.PSObject.Properties) {
      if ($node.PSObject.Properties.Name -contains $prop.Name) {
        $node.PSObject.Properties.Remove($prop.Name)
      }
    }
    $jsonOut = $doc | ConvertTo-Json -Depth 12
    [System.IO.File]::WriteAllText($TargetFile, $jsonOut + "`n", $Utf8NoBom)
    return
  }

  $parentDir = Split-Path -Parent $TargetFile
  if (-not (Test-Path $parentDir)) {
    New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
  }

  $doc = $null
  if (Test-Path $TargetFile) {
    $raw = Get-Content -Raw -Encoding UTF8 $TargetFile
    if ($raw -and $raw.Trim().Length -gt 0) {
      $doc = $raw | ConvertFrom-Json
    }
  }
  if (-not $doc) { $doc = [pscustomobject]@{} }

  $node = $doc
  foreach ($seg in $KeyPath) {
    if (-not ($node.PSObject.Properties.Name -contains $seg) -or $null -eq $node.$seg) {
      $node | Add-Member -MemberType NoteProperty -Name $seg -Value ([pscustomobject]@{}) -Force
    }
    $node = $node.$seg
  }
  foreach ($prop in $entries.PSObject.Properties) {
    $node | Add-Member -MemberType NoteProperty -Name $prop.Name -Value $prop.Value -Force
  }

  $jsonOut = $doc | ConvertTo-Json -Depth 12
  [System.IO.File]::WriteAllText($TargetFile, $jsonOut + "`n", $Utf8NoBom)
}

function Detect-InstalledTargets {
  $found = New-Object System.Collections.Generic.List[string]
  if ((Test-Path (Join-Path $env:USERPROFILE '.gemini\config')) -or (Get-Command agy -ErrorAction SilentlyContinue)) { $found.Add('antigravity') }
  if ((Get-Command claude -ErrorAction SilentlyContinue) -or (Test-Path (Join-Path $env:USERPROFILE '.claude'))) { $found.Add('claude') }
  if ((Get-Command codex -ErrorAction SilentlyContinue) -or (Test-Path (Join-Path $env:USERPROFILE '.codex'))) { $found.Add('codex') }
  if (Test-Path (Join-Path $env:USERPROFILE '.cursor')) { $found.Add('cursor') }
  if (Get-Command gemini -ErrorAction SilentlyContinue) { $found.Add('gemini') }
  if ((Test-Path (Join-Path $env:USERPROFILE '.zcode')) -or (Get-Command zcode -ErrorAction SilentlyContinue)) { $found.Add('zcode') }
  if (Test-Path (Join-Path $env:USERPROFILE '.trae')) { $found.Add('trae') }
  if (Test-Path (Join-Path $env:USERPROFILE '.qoder')) { $found.Add('qoder') }
  if ((Get-Command qwen -ErrorAction SilentlyContinue) -or (Test-Path (Join-Path $env:USERPROFILE '.qwen'))) { $found.Add('qwen') }
  if (Test-Path (Join-Path $env:USERPROFILE '.codebuddy')) { $found.Add('codebuddy') }
  if ((Get-Command kimi -ErrorAction SilentlyContinue) -or (Test-Path (Join-Path $env:USERPROFILE '.kimi-code'))) { $found.Add('kimi') }
  if (Test-Path (Join-Path $env:USERPROFILE '.comate')) { $found.Add('comate') }
  if (Test-Path (Join-Path $env:USERPROFILE '.codeium\windsurf')) { $found.Add('windsurf') }
  if ((Get-Command opencode -ErrorAction SilentlyContinue) -or (Test-Path (Join-Path $env:USERPROFILE '.config\opencode'))) { $found.Add('opencode') }
  if (Test-Path (Join-Path $env:USERPROFILE '.cline')) { $found.Add('cline') }
  if (Test-Path (Join-Path $env:USERPROFILE '.kiro')) { $found.Add('kiro') }
  if ((Get-Command openclaw -ErrorAction SilentlyContinue) -or (Test-Path (Join-Path $env:USERPROFILE '.openclaw'))) { $found.Add('openclaw') }
  if ($env:APPDATA -and (Test-Path (Join-Path $env:APPDATA 'Zed'))) { $found.Add('zed') }
  if ($env:APPDATA -and (Test-Path (Join-Path $env:APPDATA 'Block\goose'))) { $found.Add('goose') }
  if (Test-Path (Join-Path $env:USERPROFILE '.junie')) { $found.Add('junie') }
  if ($Workspace) { $found.Add('vscode') }
  return $found
}

function Invoke-PlatformTarget {
  param([string]$Platform)

  $agentsRule = Join-Path $PluginSrc 'rules\AGENTS.md'
  $marketplaceName = 'zkdx-agent-plugins'
  $pluginSelector = "${Plugin}@${marketplaceName}"

  switch ($Platform) {
    'antigravity' {
      $dest = Join-Path $env:USERPROFILE (".gemini\config\plugins\" + $Plugin)
      if ($Uninstall) {
        if (Test-Path $dest) {
          Remove-Item -Path $dest -Recurse -Force
          Write-Host "[antigravity] Removed plugin directory: $dest" -ForegroundColor Yellow
        } else {
          Write-Host "[antigravity] Plugin directory not present: $dest"
        }
        return
      }
      if (Test-Path $dest) { Remove-Item -Path $dest -Recurse -Force }
      New-Item -ItemType Directory -Path $dest -Force | Out-Null
      # Stage ONLY clean Antigravity-native plugin files (never touch config.json).
      foreach ($item in @('plugin.json', 'mcp_config.json', 'hooks.json', 'README.md', 'assets', 'rules', 'skills', 'agents')) {
        Copy-ItemIfPresent -SourcePath (Join-Path $PluginSrc $item) -DestRoot $dest
      }
      Write-Host "[antigravity] Installed '$Plugin' to: $dest" -ForegroundColor Green
      Write-Host "  Next: Open Antigravity Plugins Manager -> '$Plugin' -> Sign in / Connect via OAuth 2.1."
    }

    'claude' {
      $claudeCmd = Get-Command claude -ErrorAction SilentlyContinue
      if ($claudeCmd) {
        if ($Uninstall) {
          & claude plugin uninstall $pluginSelector
          if ($LASTEXITCODE -ne 0) { throw "claude plugin uninstall failed (exit $LASTEXITCODE)" }
          Write-Host "[claude] Uninstalled '$pluginSelector'." -ForegroundColor Yellow
          return
        }
        & claude plugin marketplace add $RepoRoot
        if ($LASTEXITCODE -ne 0) { & claude plugin marketplace update $marketplaceName }
        & claude plugin install $pluginSelector
        if ($LASTEXITCODE -ne 0) { throw "claude plugin install failed (exit $LASTEXITCODE)" }
        & claude plugin update $pluginSelector | Out-Null
        $global:LASTEXITCODE = 0
        Write-Host "[claude] Installed '${pluginSelector}' (SKILL.md + remote OIDC MCP)." -ForegroundColor Green
        Write-Host "  Next: Launch 'claude' -> run '/mcp' to authorize via OAuth 2.1, then '/${Plugin}:docs-studio-authoring'."
        return
      }
      Write-Host "[claude] Claude Code CLI not found. Install from GitHub marketplace:" -ForegroundColor Yellow
      Write-Host "  claude plugin install $Plugin --marketplace ShuraArmor/zkdx-agent-plugins"
    }

    'codex' {
      $codexCmd = Get-Command codex -ErrorAction SilentlyContinue
      if ($codexCmd) {
        if ($Uninstall) {
          & codex plugin remove $pluginSelector
          if ($LASTEXITCODE -ne 0) { throw "codex plugin remove failed (exit $LASTEXITCODE)" }
          Write-Host "[codex] Removed '$pluginSelector'." -ForegroundColor Yellow
          return
        }
        & codex plugin marketplace add $RepoRoot
        if ($LASTEXITCODE -ne 0) {
          Write-Host "[codex] Marketplace '$marketplaceName' already registered; continuing..." -ForegroundColor DarkYellow
        }
        & codex plugin add $pluginSelector
        if ($LASTEXITCODE -ne 0) { throw "codex plugin add failed (exit $LASTEXITCODE)" }
        Write-Host "[codex] Installed native plugin '${pluginSelector}' (SKILL.md + remote OIDC MCP + brand icon)." -ForegroundColor Green
        Write-Host "  Next: Run 'codex mcp login $Plugin' or open Codex to finish browser OAuth 2.1 sign-in."
        return
      }
      $codexDir = Join-Path $env:USERPROFILE '.codex'
      $codexCfg = Join-Path $codexDir 'config.toml'
      $sectionHeader = '[mcp_servers.zkdx_docs_studio]'
      if ($Uninstall) {
        Write-Host "[codex] 'codex' CLI not found; remove $sectionHeader manually from: $codexCfg" -ForegroundColor Yellow
        return
      }
      if (-not (Test-Path $codexDir)) { New-Item -ItemType Directory -Path $codexDir -Force | Out-Null }
      $existing = if (Test-Path $codexCfg) { Get-Content -Raw -Encoding UTF8 $codexCfg } else { '' }
      if (-not ($existing -and $existing.Contains($sectionHeader))) {
        $block = "`n# Added by zkdx-agent-plugins ($Plugin)`n[mcp_servers.zkdx_docs_studio]`nurl = `"https://developers.sys-forge.com/studio/api/mcp`"`noauth_resource = `"https://developers.sys-forge.com/studio/api/mcp`"`nenabled = true`n"
        [System.IO.File]::AppendAllText($codexCfg, $block, $Utf8NoBom)
      }
      Write-Host "[codex] Configured fallback MCP in: $codexCfg (or run 'codex plugin marketplace add ShuraArmor/zkdx-agent-plugins')." -ForegroundColor Green
    }

    'cursor' {
      $baseDir = if ($Workspace) { $Workspace } else { $env:USERPROFILE }
      $mcpFile = Join-Path $baseDir '.cursor\mcp.json'
      $skillsDir = Join-Path $baseDir '.cursor\skills'
      $snippetFile = Join-Path $PluginSrc 'clients\cursor-mcp.json'
      if ($Uninstall) {
        Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcpServers') -SnippetFile $snippetFile -Remove
        Sync-PluginSkills -SkillsDestRoot $skillsDir -Remove
        if ($Workspace) { Sync-RuleFile -DestFile (Join-Path $Workspace '.cursor\rules\docs-studio.mdc') -Remove }
        Write-Host "[cursor] Removed '$Plugin' from $baseDir\.cursor" -ForegroundColor Yellow
        return
      }
      Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcpServers') -SnippetFile $snippetFile
      Sync-PluginSkills -SkillsDestRoot $skillsDir
      if ($Workspace) {
        Sync-RuleFile -SourceFile (Join-Path $PluginSrc '.cursor\rules\docs-studio.mdc') -DestFile (Join-Path $Workspace '.cursor\rules\docs-studio.mdc')
      }
      Write-Host "[cursor] Merged MCP + Skills into: $baseDir\.cursor" -ForegroundColor Green
      Write-Host "  Tip: Cursor also supports native marketplace via repo root .cursor-plugin/marketplace.json."
    }

    'vscode' {
      $baseDir = if ($Workspace) { $Workspace } else { (Get-Location).Path }
      $mcpFile = Join-Path $baseDir '.vscode\mcp.json'
      $snippetFile = Join-Path $PluginSrc 'clients\vscode-mcp.json'
      if ($Uninstall) {
        Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('servers') -SnippetFile $snippetFile -Remove
        Write-Host "[vscode] Removed '$Plugin' from $mcpFile" -ForegroundColor Yellow
        return
      }
      Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('servers') -SnippetFile $snippetFile
      Write-Host "[vscode] Merged MCP server into: $mcpFile" -ForegroundColor Green
      Write-Host "  Tip: VS Code / GitHub Copilot also supports native marketplace via .github/plugin/marketplace.json."
    }

    'gemini' {
      $geminiCmd = Get-Command gemini -ErrorAction SilentlyContinue
      if ($geminiCmd) {
        if ($Uninstall) {
          & gemini extensions uninstall $Plugin
          Write-Host "[gemini] Uninstalled extension '$Plugin'." -ForegroundColor Yellow
          return
        }
        & gemini extensions link $PluginSrc
        Write-Host "[gemini] Linked Gemini CLI extension from: $PluginSrc" -ForegroundColor Green
        return
      }
      Write-Host "[gemini] Gemini CLI not found in PATH. Link locally with:" -ForegroundColor Yellow
      Write-Host "  gemini extensions link `"$PluginSrc`""
    }

    'zcode' {
      $zcodeCmd = Get-Command zcode -ErrorAction SilentlyContinue
      if ($zcodeCmd -and -not $Workspace) {
        if ($Uninstall) {
          & zcode plugins uninstall $pluginSelector
          if ($LASTEXITCODE -ne 0) { throw "zcode plugins uninstall failed (exit $LASTEXITCODE)" }
          Write-Host "[zcode] Uninstalled '$pluginSelector'." -ForegroundColor Yellow
          return
        }
        & zcode plugins marketplace add $RepoRoot
        if ($LASTEXITCODE -ne 0) {
          Write-Host "[zcode] Marketplace '$marketplaceName' already registered; continuing..." -ForegroundColor DarkYellow
        }
        & zcode plugins install $pluginSelector
        if ($LASTEXITCODE -ne 0) {
          & zcode plugins update $pluginSelector
          if ($LASTEXITCODE -ne 0) { throw "zcode plugins install/update failed (exit $LASTEXITCODE)" }
        }
        Write-Host "[zcode] Installed native plugin '${pluginSelector}' (SKILL.md + remote OIDC MCP)." -ForegroundColor Green
        Write-Host "  Next: Open ZCode -> run '/mcp' to authorize zkdx-docs-studio via OAuth 2.1."
        return
      }
      $baseDir = if ($Workspace) { $Workspace } else { $env:USERPROFILE }
      $mcpFile = if ($Workspace) { Join-Path $Workspace '.zcode\config.json' } else { Join-Path $env:USERPROFILE '.zcode\cli\config.json' }
      $skillsDir = Join-Path $baseDir '.zcode\skills'
      $snippetFile = Join-Path $PluginSrc 'clients\zcode-mcp.json'
      if ($Uninstall) {
        Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcp', 'servers') -SnippetFile $snippetFile -Remove
        Sync-PluginSkills -SkillsDestRoot $skillsDir -Remove
        Write-Host "[zcode] Removed '$Plugin' from $mcpFile and $skillsDir" -ForegroundColor Yellow
        return
      }
      Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcp', 'servers') -SnippetFile $snippetFile
      Sync-PluginSkills -SkillsDestRoot $skillsDir
      Write-Host "[zcode] Merged MCP (mcp.servers) into $mcpFile and Skills into $skillsDir" -ForegroundColor Green
      Write-Host "  Tip: ZCode CLI also supports native marketplace install:"
      Write-Host "    zcode plugins marketplace add ShuraArmor/zkdx-agent-plugins"
      Write-Host "    zcode plugins install $pluginSelector"
    }

    'trae' {
      $baseDir = if ($Workspace) { $Workspace } else { $env:USERPROFILE }
      $mcpFile = Join-Path $baseDir '.trae\mcp.json'
      $skillsDir = Join-Path $baseDir '.trae\skills'
      $ruleDst = Join-Path $baseDir '.trae\rules\zkdx-docs-studio.md'
      $snippetFile = Join-Path $PluginSrc 'clients\trae-mcp.json'
      if ($Uninstall) {
        Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcpServers') -SnippetFile $snippetFile -Remove
        Sync-PluginSkills -SkillsDestRoot $skillsDir -Remove
        Sync-RuleFile -DestFile $ruleDst -Remove
        Write-Host "[trae] Removed '$Plugin' from $baseDir\.trae" -ForegroundColor Yellow
        return
      }
      Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcpServers') -SnippetFile $snippetFile
      Sync-PluginSkills -SkillsDestRoot $skillsDir
      Sync-RuleFile -SourceFile $agentsRule -DestFile $ruleDst
      Write-Host "[trae] Installed MCP + Skills + Rules into: $baseDir\.trae" -ForegroundColor Green
      Write-Host "  Next: In Trae Settings -> MCP enable Project MCP (if your version doesn't pop OAuth, add a Docs Studio PAT header)."
    }

    'qoder' {
      $baseDir = if ($Workspace) { $Workspace } else { $env:USERPROFILE }
      $mcpFile = Join-Path $baseDir '.qoder\mcp.json'
      $skillsDir = Join-Path $baseDir '.qoder\skills'
      $ruleDst = Join-Path $baseDir '.qoder\rules\zkdx-docs-studio.md'
      $snippetFile = Join-Path $PluginSrc 'clients\qoder-mcp.json'
      if ($Uninstall) {
        Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcpServers') -SnippetFile $snippetFile -Remove
        Sync-PluginSkills -SkillsDestRoot $skillsDir -Remove
        Sync-RuleFile -DestFile $ruleDst -Remove
        Write-Host "[qoder] Removed '$Plugin' from $baseDir\.qoder" -ForegroundColor Yellow
        return
      }
      Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcpServers') -SnippetFile $snippetFile
      Sync-PluginSkills -SkillsDestRoot $skillsDir
      Sync-RuleFile -SourceFile $agentsRule -DestFile $ruleDst
      Write-Host "[qoder] Installed MCP + Skills + Rules into: $baseDir\.qoder (.qoder-plugin/plugin.json ready)" -ForegroundColor Green
    }

    'qwen' {
      $qwenCmd = Get-Command qwen -ErrorAction SilentlyContinue
      if ($qwenCmd) {
        if ($Uninstall) {
          & qwen extensions uninstall $Plugin
          Write-Host "[qwen] Uninstalled Qwen Code extension '$Plugin'." -ForegroundColor Yellow
          return
        }
        & qwen extensions link $PluginSrc
        Write-Host "[qwen] Linked Qwen Code CLI extension from: $PluginSrc (qwen-extension.json)" -ForegroundColor Green
        return
      }
      $baseDir = if ($Workspace) { $Workspace } else { $env:USERPROFILE }
      $settingsFile = Join-Path $env:USERPROFILE '.qwen\settings.json'
      $skillsDir = Join-Path $baseDir '.qwen\skills'
      $snippetFile = Join-Path $PluginSrc 'clients\qwen-settings.json'
      if ($Uninstall) {
        Merge-JsonPathMap -TargetFile $settingsFile -KeyPath @('mcpServers') -SnippetFile $snippetFile -Remove
        Sync-PluginSkills -SkillsDestRoot $skillsDir -Remove
        Write-Host "[qwen] Removed '$Plugin' from $settingsFile" -ForegroundColor Yellow
        return
      }
      Merge-JsonPathMap -TargetFile $settingsFile -KeyPath @('mcpServers') -SnippetFile $snippetFile
      Sync-PluginSkills -SkillsDestRoot $skillsDir
      Write-Host "[qwen] Merged MCP into $settingsFile and Skills into $skillsDir" -ForegroundColor Green
    }

    'codebuddy' {
      $baseDir = if ($Workspace) { $Workspace } else { $env:USERPROFILE }
      $mcpFile = Join-Path $baseDir '.codebuddy\mcp.json'
      $skillsDir = Join-Path $baseDir '.codebuddy\skills'
      $ruleDst = Join-Path $baseDir '.codebuddy\rules\zkdx-docs-studio.md'
      $snippetFile = Join-Path $PluginSrc 'clients\codebuddy-mcp.json'
      if ($Uninstall) {
        Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcpServers') -SnippetFile $snippetFile -Remove
        Sync-PluginSkills -SkillsDestRoot $skillsDir -Remove
        Sync-RuleFile -DestFile $ruleDst -Remove
        Write-Host "[codebuddy] Removed '$Plugin' from $baseDir\.codebuddy" -ForegroundColor Yellow
        return
      }
      Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcpServers') -SnippetFile $snippetFile
      Sync-PluginSkills -SkillsDestRoot $skillsDir
      Sync-RuleFile -SourceFile $agentsRule -DestFile $ruleDst
      Write-Host "[codebuddy] Installed MCP + Skills + Rules into: $baseDir\.codebuddy" -ForegroundColor Green
    }

    'kimi' {
      $baseDir = if ($Workspace) { $Workspace } else { $env:USERPROFILE }
      $mcpFile = Join-Path $baseDir '.kimi-code\mcp.json'
      $skillsDir = Join-Path $baseDir '.agents\skills'
      $snippetFile = Join-Path $PluginSrc 'clients\kimi-mcp.json'
      if ($Uninstall) {
        Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcpServers') -SnippetFile $snippetFile -Remove
        Sync-PluginSkills -SkillsDestRoot $skillsDir -Remove
        Write-Host "[kimi] Removed '$Plugin' from $mcpFile" -ForegroundColor Yellow
        return
      }
      Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcpServers') -SnippetFile $snippetFile
      Sync-PluginSkills -SkillsDestRoot $skillsDir
      Write-Host "[kimi] Installed MCP into $mcpFile and shared Agent Skills into $skillsDir" -ForegroundColor Green
      Write-Host "  Next: Launch 'kimi' -> run '/mcp' to verify zkdx-docs-studio."
    }

    'comate' {
      $baseDir = if ($Workspace) { $Workspace } else { $env:USERPROFILE }
      $mcpFile = Join-Path $baseDir '.comate\mcp.json'
      $ruleDst = Join-Path $baseDir '.comate\rules\zkdx-docs-studio.md'
      $snippetFile = Join-Path $PluginSrc 'clients\comate-mcp.json'
      if ($Uninstall) {
        Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcpServers') -SnippetFile $snippetFile -Remove
        Sync-RuleFile -DestFile $ruleDst -Remove
        Write-Host "[comate] Removed '$Plugin' from $baseDir\.comate" -ForegroundColor Yellow
        return
      }
      Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcpServers') -SnippetFile $snippetFile
      Sync-RuleFile -SourceFile $agentsRule -DestFile $ruleDst
      Write-Host "[comate] Installed MCP + Rules into: $baseDir\.comate" -ForegroundColor Green
    }

    'windsurf' {
      $mcpFile = Join-Path $env:USERPROFILE '.codeium\windsurf\mcp_config.json'
      $skillsDir = if ($Workspace) { Join-Path $Workspace '.windsurf\skills' } else { Join-Path $env:USERPROFILE '.codeium\windsurf\skills' }
      $snippetFile = Join-Path $PluginSrc 'clients\windsurf-mcp.json'
      if ($Uninstall) {
        Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcpServers') -SnippetFile $snippetFile -Remove
        Sync-PluginSkills -SkillsDestRoot $skillsDir -Remove
        if ($Workspace) { Sync-RuleFile -DestFile (Join-Path $Workspace '.windsurf\rules\docs-studio.md') -Remove }
        Write-Host "[windsurf] Removed '$Plugin' from $mcpFile" -ForegroundColor Yellow
        return
      }
      Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcpServers') -SnippetFile $snippetFile
      Sync-PluginSkills -SkillsDestRoot $skillsDir
      if ($Workspace) {
        Sync-RuleFile -SourceFile (Join-Path $PluginSrc '.windsurf\rules\docs-studio.md') -DestFile (Join-Path $Workspace '.windsurf\rules\docs-studio.md')
      }
      Write-Host "[windsurf] Merged serverUrl MCP into $mcpFile and Skills into $skillsDir" -ForegroundColor Green
      Write-Host "  Next: Open Cascade MCP panel -> Refresh -> complete OAuth 2.1 login."
    }

    'opencode' {
      $cfgFile = if ($Workspace) { Join-Path $Workspace 'opencode.json' } else { Join-Path $env:USERPROFILE '.config\opencode\opencode.json' }
      $skillsDir = if ($Workspace) { Join-Path $Workspace '.opencode\skills' } else { Join-Path $env:USERPROFILE '.config\opencode\skills' }
      $snippetFile = Join-Path $PluginSrc 'clients\opencode.json'
      if ($Uninstall) {
        Merge-JsonPathMap -TargetFile $cfgFile -KeyPath @('mcp', 'servers') -SnippetFile $snippetFile -Remove
        Sync-PluginSkills -SkillsDestRoot $skillsDir -Remove
        Write-Host "[opencode] Removed '$Plugin' from $cfgFile" -ForegroundColor Yellow
        return
      }
      Merge-JsonPathMap -TargetFile $cfgFile -KeyPath @('mcp', 'servers') -SnippetFile $snippetFile
      Sync-PluginSkills -SkillsDestRoot $skillsDir
      Write-Host "[opencode] Merged remote MCP into $cfgFile and Skills into $skillsDir" -ForegroundColor Green
      Write-Host "  Next: Run 'opencode mcp auth zkdx-docs-studio' (or '/mcps' inside OpenCode)."
    }

    'cline' {
      $mcpFile = Join-Path $env:USERPROFILE '.cline\data\settings\cline_mcp_settings.json'
      $baseDir = if ($Workspace) { $Workspace } else { $env:USERPROFILE }
      $skillsDir = Join-Path $baseDir '.cline\skills'
      $snippetFile = Join-Path $PluginSrc 'clients\cline-mcp.json'
      if ($Uninstall) {
        Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcpServers') -SnippetFile $snippetFile -Remove
        Sync-PluginSkills -SkillsDestRoot $skillsDir -Remove
        if ($Workspace) { Sync-RuleFile -DestFile (Join-Path $Workspace '.clinerules\zkdx-docs-studio.md') -Remove }
        Write-Host "[cline] Removed '$Plugin' from $mcpFile" -ForegroundColor Yellow
        return
      }
      Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcpServers') -SnippetFile $snippetFile
      Sync-PluginSkills -SkillsDestRoot $skillsDir
      if ($Workspace) {
        Sync-RuleFile -SourceFile $agentsRule -DestFile (Join-Path $Workspace '.clinerules\zkdx-docs-studio.md')
      }
      Write-Host "[cline] Merged streamableHttp MCP into $mcpFile and Skills into $skillsDir" -ForegroundColor Green
    }

    'roo' {
      $baseDir = if ($Workspace) { $Workspace } else { (Get-Location).Path }
      $mcpFile = Join-Path $baseDir '.roo\mcp.json'
      $skillsDir = Join-Path $baseDir '.roo\skills'
      $ruleDst = Join-Path $baseDir '.roo\rules\zkdx-docs-studio.md'
      $snippetFile = Join-Path $PluginSrc 'clients\roo-mcp.json'
      if ($Uninstall) {
        Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcpServers') -SnippetFile $snippetFile -Remove
        Sync-PluginSkills -SkillsDestRoot $skillsDir -Remove
        Sync-RuleFile -DestFile $ruleDst -Remove
        Write-Host "[roo] Removed '$Plugin' from $baseDir\.roo" -ForegroundColor Yellow
        return
      }
      Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcpServers') -SnippetFile $snippetFile
      Sync-PluginSkills -SkillsDestRoot $skillsDir
      Sync-RuleFile -SourceFile $agentsRule -DestFile $ruleDst
      Write-Host "[roo] Installed streamable-http MCP + Skills + Rules into: $baseDir\.roo" -ForegroundColor Green
    }

    'kiro' {
      $baseDir = if ($Workspace) { $Workspace } else { $env:USERPROFILE }
      $dest = Join-Path $baseDir (".kiro\powers\" + $Plugin)
      if ($Uninstall) {
        if (Test-Path $dest) { Remove-Item -Path $dest -Recurse -Force }
        Write-Host "[kiro] Removed Kiro Power directory: $dest" -ForegroundColor Yellow
        return
      }
      if (Test-Path $dest) { Remove-Item -Path $dest -Recurse -Force }
      New-Item -ItemType Directory -Path $dest -Force | Out-Null
      foreach ($item in @('POWER.md', 'mcp.json', 'skills', 'rules', 'assets', 'README.md')) {
        Copy-ItemIfPresent -SourcePath (Join-Path $PluginSrc $item) -DestRoot $dest
      }
      Write-Host "[kiro] Installed Kiro Power '$Plugin' to: $dest" -ForegroundColor Green
    }

    'openclaw' {
      $dest = Join-Path $env:USERPROFILE (".openclaw\plugins\" + $Plugin)
      $cfgFile = Join-Path $env:USERPROFILE '.openclaw\openclaw.json'
      $snippetFile = Join-Path $PluginSrc 'clients\openclaw-mcp.json'
      if ($Uninstall) {
        if (Test-Path $dest) { Remove-Item -Path $dest -Recurse -Force }
        Merge-JsonPathMap -TargetFile $cfgFile -KeyPath @('mcp', 'servers') -SnippetFile $snippetFile -Remove
        Write-Host "[openclaw] Removed '$Plugin' from $dest and $cfgFile" -ForegroundColor Yellow
        return
      }
      if (Test-Path $dest) { Remove-Item -Path $dest -Recurse -Force }
      New-Item -ItemType Directory -Path $dest -Force | Out-Null
      foreach ($item in @('openclaw.plugin.json', 'skills', 'rules', 'assets', 'README.md')) {
        Copy-ItemIfPresent -SourcePath (Join-Path $PluginSrc $item) -DestRoot $dest
      }
      Merge-JsonPathMap -TargetFile $cfgFile -KeyPath @('mcp', 'servers') -SnippetFile $snippetFile
      Write-Host "[openclaw] Installed OpenClaw plugin to $dest and merged MCP into $cfgFile" -ForegroundColor Green
    }

    'zed' {
      $zedCfg = Join-Path $env:APPDATA 'Zed\settings.json'
      $snippetFile = Join-Path $PluginSrc 'clients\zed-settings.json'
      if ($Uninstall) {
        Merge-JsonPathMap -TargetFile $zedCfg -KeyPath @('context_servers') -SnippetFile $snippetFile -Remove
        Write-Host "[zed] Removed '$Plugin' from $zedCfg" -ForegroundColor Yellow
        return
      }
      Merge-JsonPathMap -TargetFile $zedCfg -KeyPath @('context_servers') -SnippetFile $snippetFile
      Write-Host "[zed] Merged context_servers entry into: $zedCfg" -ForegroundColor Green
      Write-Host "  Next: Open Zed Agent Panel -> click 'Authenticate' on zkdx-docs-studio (OAuth 2.1)."
    }

    'goose' {
      $gooseDir = Join-Path $env:APPDATA 'Block\goose\config'
      $gooseCfg = Join-Path $gooseDir 'config.yaml'
      $markerStart = "# BEGIN zkdx-agent-plugins ($Plugin)"
      $markerEnd = "# END zkdx-agent-plugins ($Plugin)"
      if ($Uninstall) {
        if (Test-Path $gooseCfg) {
          $content = Get-Content -Raw -Encoding UTF8 $gooseCfg
          $pattern = "(?s)\r?\n?$([regex]::Escape($markerStart)).*?$([regex]::Escape($markerEnd))\r?\n?"
          $cleaned = [regex]::Replace($content, $pattern, "`n")
          [System.IO.File]::WriteAllText($gooseCfg, $cleaned, $Utf8NoBom)
        }
        Write-Host "[goose] Removed '$Plugin' extension block from: $gooseCfg" -ForegroundColor Yellow
        return
      }
      if (-not (Test-Path $gooseDir)) { New-Item -ItemType Directory -Path $gooseDir -Force | Out-Null }
      $existing = if (Test-Path $gooseCfg) { Get-Content -Raw -Encoding UTF8 $gooseCfg } else { '' }
      if (-not ($existing -and $existing.Contains('zkdx_docs_studio:'))) {
        $entry = if ($existing -and ($existing -match '(?m)^extensions:\s*$')) {
          "`n$markerStart`n  zkdx_docs_studio:`n    name: `"Chaos & Order Docs Studio (Beta)`"`n    type: streamable_http`n    uri: `"https://developers.sys-forge.com/studio/api/mcp`"`n    enabled: true`n    timeout: 300`n$markerEnd`n"
        } else {
          "`n$markerStart`nextensions:`n  zkdx_docs_studio:`n    name: `"Chaos & Order Docs Studio (Beta)`"`n    type: streamable_http`n    uri: `"https://developers.sys-forge.com/studio/api/mcp`"`n    enabled: true`n    timeout: 300`n$markerEnd`n"
        }
        [System.IO.File]::AppendAllText($gooseCfg, $entry, $Utf8NoBom)
      }
      Write-Host "[goose] Configured streamable_http extension in: $gooseCfg" -ForegroundColor Green
    }

    'junie' {
      $baseDir = if ($Workspace) { $Workspace } else { $env:USERPROFILE }
      $skillsDir = Join-Path $baseDir '.junie\skills'
      $mcpFile = Join-Path $baseDir '.junie\mcp.json'
      $snippetFile = Join-Path $PluginSrc 'clients\jetbrains-mcp.json'
      if ($Uninstall) {
        Sync-PluginSkills -SkillsDestRoot $skillsDir -Remove
        Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcpServers') -SnippetFile $snippetFile -Remove
        Write-Host "[junie] Removed '$Plugin' from $baseDir\.junie" -ForegroundColor Yellow
        return
      }
      Sync-PluginSkills -SkillsDestRoot $skillsDir
      Merge-JsonPathMap -TargetFile $mcpFile -KeyPath @('mcpServers') -SnippetFile $snippetFile
      Write-Host "[junie] Installed Skills + MCP snippet into: $baseDir\.junie" -ForegroundColor Green
      Write-Host "  Tip: In JetBrains IDE Settings -> Tools -> AI Assistant -> MCP, import $mcpFile."
    }
  }
}

if ($Target -eq 'auto') {
  $detected = Detect-InstalledTargets
  if ($detected.Count -eq 0) {
    Write-Host "[auto] No known AI agent platform directories/CLIs detected on this machine." -ForegroundColor Yellow
    Write-Host "  Specify an explicit platform, e.g.: -Target antigravity | claude | codex | cursor | zcode | trae | opencode"
    exit 0
  }
  Write-Host "[auto] Detected installed platform(s): $($detected -join ', ')" -ForegroundColor Cyan
  foreach ($p in $detected) {
    Invoke-PlatformTarget -Platform $p
  }
} elseif ($Target -eq 'all') {
  $allTargets = @(
    'antigravity', 'claude', 'codex', 'cursor', 'gemini',
    'zcode', 'trae', 'qoder', 'qwen', 'codebuddy', 'kimi', 'comate',
    'windsurf', 'opencode', 'cline', 'kiro', 'openclaw', 'zed', 'goose', 'junie'
  )
  if ($Workspace) { $allTargets += @('vscode', 'roo') }
  foreach ($p in $allTargets) {
    Invoke-PlatformTarget -Platform $p
  }
} else {
  Invoke-PlatformTarget -Platform $Target
}
