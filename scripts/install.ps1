<#
.SYNOPSIS
  Install or uninstall Chaos & Order (沌序科技) AI agent plugins across platforms.

.DESCRIPTION
  Supports: antigravity, claude, cursor, gemini, codex, vscode.
  For Antigravity, stages ONLY the clean native bundle into
  %USERPROFILE%\.gemini\config\plugins\<Plugin>\ and NEVER modifies config.json.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target antigravity
  powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target cursor -Workspace D:\my-project
  powershell -ExecutionPolicy Bypass -File scripts/install.ps1 -Target antigravity -Uninstall
#>
[CmdletBinding()]
param(
  [ValidateSet('antigravity', 'claude', 'cursor', 'gemini', 'codex', 'vscode')]
  [string]$Target = 'antigravity',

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

function Copy-ItemIfPresent {
  param(
    [string]$SourcePath,
    [string]$DestRoot
  )
  if (Test-Path $SourcePath) {
    Copy-Item -Path $SourcePath -Destination $DestRoot -Recurse -Force
  }
}

function Merge-JsonMap {
  param(
    [string]$TargetFile,
    [string]$RootKey,
    [string]$SnippetFile
  )
  $snippet = Get-Content -Raw -Encoding UTF8 $SnippetFile | ConvertFrom-Json
  $entries = $snippet.$RootKey
  if (-not $entries) {
    throw "Snippet $SnippetFile does not contain root key '$RootKey'"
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
  if (-not $doc) {
    $doc = [pscustomobject]@{}
  }
  if (-not ($doc.PSObject.Properties.Name -contains $RootKey) -or -not $doc.$RootKey) {
    $doc | Add-Member -MemberType NoteProperty -Name $RootKey -Value ([pscustomobject]@{}) -Force
  }

  foreach ($prop in $entries.PSObject.Properties) {
    $doc.$RootKey | Add-Member -MemberType NoteProperty -Name $prop.Name -Value $prop.Value -Force
  }

  $jsonOut = $doc | ConvertTo-Json -Depth 10
  [System.IO.File]::WriteAllText($TargetFile, $jsonOut + "`n", (New-Object System.Text.UTF8Encoding($false)))
}

function Remove-JsonMapKeys {
  param(
    [string]$TargetFile,
    [string]$RootKey,
    [string]$SnippetFile
  )
  if (-not (Test-Path $TargetFile)) { return }
  $snippet = Get-Content -Raw -Encoding UTF8 $SnippetFile | ConvertFrom-Json
  $doc = Get-Content -Raw -Encoding UTF8 $TargetFile | ConvertFrom-Json
  if (-not $doc -or -not ($doc.PSObject.Properties.Name -contains $RootKey)) { return }
  foreach ($prop in $snippet.$RootKey.PSObject.Properties) {
    if ($doc.$RootKey.PSObject.Properties.Name -contains $prop.Name) {
      $doc.$RootKey.PSObject.Properties.Remove($prop.Name)
    }
  }
  $jsonOut = $doc | ConvertTo-Json -Depth 10
  [System.IO.File]::WriteAllText($TargetFile, $jsonOut + "`n", (New-Object System.Text.UTF8Encoding($false)))
}

switch ($Target) {
  'antigravity' {
    $dest = Join-Path $env:USERPROFILE (".gemini\config\plugins\" + $Plugin)
    if ($Uninstall) {
      if (Test-Path $dest) {
        Remove-Item -Path $dest -Recurse -Force
        Write-Host "[antigravity] Removed plugin directory: $dest" -ForegroundColor Yellow
      } else {
        Write-Host "[antigravity] Plugin directory not present: $dest"
      }
      break
    }

    if (Test-Path $dest) {
      Remove-Item -Path $dest -Recurse -Force
    }
    New-Item -ItemType Directory -Path $dest -Force | Out-Null

    # Stage ONLY clean Antigravity-native plugin files (never touch config.json).
    $nativeItems = @(
      'plugin.json',
      'mcp_config.json',
      'hooks.json',
      'README.md',
      'assets',
      'rules',
      'skills',
      'agents'
    )
    foreach ($item in $nativeItems) {
      Copy-ItemIfPresent -SourcePath (Join-Path $PluginSrc $item) -DestRoot $dest
    }

    Write-Host "[antigravity] Installed '$Plugin' to: $dest" -ForegroundColor Green
    Write-Host "  Next: Open Antigravity Plugins Manager -> '$Plugin' -> Sign in / Connect via OAuth 2.1."
  }

  'cursor' {
    $baseDir = if ($Workspace) { $Workspace } else { $env:USERPROFILE }
    $mcpFile = Join-Path $baseDir '.cursor\mcp.json'
    $snippetFile = Join-Path $PluginSrc 'clients\cursor-mcp.json'

    if ($Uninstall) {
      Remove-JsonMapKeys -TargetFile $mcpFile -RootKey 'mcpServers' -SnippetFile $snippetFile
      if ($Workspace) {
        $ruleDst = Join-Path $Workspace '.cursor\rules\docs-studio.mdc'
        if (Test-Path $ruleDst) { Remove-Item $ruleDst -Force }
      }
      Write-Host "[cursor] Removed '$Plugin' entries from $mcpFile" -ForegroundColor Yellow
      break
    }

    Merge-JsonMap -TargetFile $mcpFile -RootKey 'mcpServers' -SnippetFile $snippetFile
    if ($Workspace -and (Test-Path (Join-Path $PluginSrc '.cursor\rules'))) {
      $rulesDst = Join-Path $Workspace '.cursor\rules'
      New-Item -ItemType Directory -Path $rulesDst -Force | Out-Null
      Copy-Item -Path (Join-Path $PluginSrc '.cursor\rules\*') -Destination $rulesDst -Force
    }
    Write-Host "[cursor] Merged MCP server into: $mcpFile" -ForegroundColor Green
    Write-Host "  Next: Open Cursor Settings -> Tools & MCP -> click 'Connect' on zkdx-docs-studio."
  }

  'vscode' {
    $baseDir = if ($Workspace) { $Workspace } else { (Get-Location).Path }
    $mcpFile = Join-Path $baseDir '.vscode\mcp.json'
    $snippetFile = Join-Path $PluginSrc 'clients\vscode-mcp.json'

    if ($Uninstall) {
      Remove-JsonMapKeys -TargetFile $mcpFile -RootKey 'servers' -SnippetFile $snippetFile
      Write-Host "[vscode] Removed '$Plugin' from $mcpFile" -ForegroundColor Yellow
      break
    }

    Merge-JsonMap -TargetFile $mcpFile -RootKey 'servers' -SnippetFile $snippetFile
    Write-Host "[vscode] Merged MCP server into: $mcpFile" -ForegroundColor Green
    Write-Host "  Next: Reload VS Code -> MCP Servers -> Start 'zkdx-docs-studio' to trigger OAuth login."
  }

  'codex' {
    $marketplaceName = 'zkdx-agent-plugins'
    $pluginSelector = "${Plugin}@${marketplaceName}"
    $codexCmd = Get-Command codex -ErrorAction SilentlyContinue

    if ($codexCmd) {
      if ($Uninstall) {
        Write-Host "[codex] Uninstalling native plugin '${pluginSelector}'..." -ForegroundColor Yellow
        & codex plugin remove $pluginSelector
        if ($LASTEXITCODE -ne 0) { throw "codex plugin remove failed (exit $LASTEXITCODE)" }
        Write-Host "[codex] Removed '$pluginSelector' cleanly." -ForegroundColor Yellow
        break
      }

      Write-Host "[codex] Registering local marketplace '$marketplaceName' from: $RepoRoot" -ForegroundColor Cyan
      & codex plugin marketplace add $RepoRoot
      if ($LASTEXITCODE -ne 0) {
        Write-Host "[codex] Marketplace '$marketplaceName' may already be registered; continuing with plugin add..." -ForegroundColor DarkYellow
      }
      Write-Host "[codex] Installing native plugin '${pluginSelector}'..." -ForegroundColor Cyan
      & codex plugin add $pluginSelector
      if ($LASTEXITCODE -ne 0) { throw "codex plugin add failed (exit $LASTEXITCODE)" }
      Write-Host "[codex] Installed native plugin '${pluginSelector}' (includes SKILL.md + remote OIDC MCP + brand icon)." -ForegroundColor Green
      Write-Host "  Next: Open Codex or run 'codex plugin list --marketplace $marketplaceName' and complete browser OAuth 2.1 login on first use."
      break
    }

    # Fallback when codex CLI is not installed yet: append standalone MCP entry to ~/.codex/config.toml
    $codexDir = Join-Path $env:USERPROFILE '.codex'
    $codexCfg = Join-Path $codexDir 'config.toml'
    $sectionHeader = '[mcp_servers.zkdx_docs_studio]'

    if ($Uninstall) {
      Write-Host "[codex] 'codex' CLI not found; please remove $sectionHeader manually from: $codexCfg" -ForegroundColor Yellow
      break
    }

    if (-not (Test-Path $codexDir)) {
      New-Item -ItemType Directory -Path $codexDir -Force | Out-Null
    }
    $existing = if (Test-Path $codexCfg) { Get-Content -Raw -Encoding UTF8 $codexCfg } else { '' }
    if ($existing -and $existing.Contains($sectionHeader)) {
      Write-Host "[codex] $sectionHeader already configured in: $codexCfg" -ForegroundColor Cyan
    } else {
      $block = "`n# Added by zkdx-agent-plugins ($Plugin)`n[mcp_servers.zkdx_docs_studio]`nurl = `"https://developers.sys-forge.com/studio/api/mcp`"`noauth_resource = `"https://developers.sys-forge.com/studio/api/mcp`"`nenabled = true`n"
      [System.IO.File]::AppendAllText($codexCfg, $block, (New-Object System.Text.UTF8Encoding($false)))
      Write-Host "[codex] Appended $sectionHeader to: $codexCfg" -ForegroundColor Green
    }
    Write-Host "  Next: Install Codex CLI and run 'codex plugin marketplace add `"$RepoRoot`"' && 'codex plugin add $pluginSelector'."
  }

  'claude' {
    $marketplaceName = 'zkdx-agent-plugins'
    $pluginSelector = "${Plugin}@${marketplaceName}"
    $claudeCmd = Get-Command claude -ErrorAction SilentlyContinue

    if ($claudeCmd) {
      if ($Uninstall) {
        Write-Host "[claude] Uninstalling plugin '${pluginSelector}'..." -ForegroundColor Yellow
        & claude plugin uninstall $pluginSelector
        if ($LASTEXITCODE -ne 0) { throw "claude plugin uninstall failed (exit $LASTEXITCODE)" }
        Write-Host "[claude] Uninstalled '$pluginSelector'." -ForegroundColor Yellow
        break
      }

      Write-Host "[claude] Registering marketplace '$marketplaceName' from: $RepoRoot" -ForegroundColor Cyan
      & claude plugin marketplace add $RepoRoot
      if ($LASTEXITCODE -ne 0) {
        Write-Host "[claude] Marketplace '$marketplaceName' may already exist; refreshing..." -ForegroundColor DarkYellow
        & claude plugin marketplace update $marketplaceName
      }
      Write-Host "[claude] Installing plugin '${pluginSelector}'..." -ForegroundColor Cyan
      & claude plugin install $pluginSelector
      if ($LASTEXITCODE -ne 0) { throw "claude plugin install failed (exit $LASTEXITCODE)" }
      Write-Host "[claude] Installed '${pluginSelector}' (includes SKILL.md + remote OIDC MCP)." -ForegroundColor Green
      Write-Host "  Next: Launch 'claude' -> run '/mcp' to sign in via Docs Studio OAuth 2.1, then invoke '/${Plugin}:docs-studio-authoring'."
      break
    }

    if ($Uninstall) {
      Write-Host "[claude] Run: claude plugin uninstall $pluginSelector" -ForegroundColor Yellow
      break
    }
    Write-Host "[claude] Claude Code CLI not found in PATH. Plugin marketplace is ready at:" -ForegroundColor Yellow
    Write-Host "  $RepoRoot"
    Write-Host "  Install with: claude plugin install $Plugin --marketplace `"$RepoRoot`""
    Write-Host "  Dev session:  claude --plugin-dir `"$PluginSrc`""
  }

  'gemini' {
    if ($Uninstall) {
      Write-Host "[gemini] Run: gemini extensions uninstall $Plugin" -ForegroundColor Yellow
      break
    }
    Write-Host "[gemini] Gemini CLI extension directory is ready at:" -ForegroundColor Green
    Write-Host "  $PluginSrc"
    Write-Host ""
    Write-Host "  Link locally: gemini extensions link `"$PluginSrc`""
  }
}
