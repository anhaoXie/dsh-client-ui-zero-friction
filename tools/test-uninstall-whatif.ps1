# 离线测试：uninstall.ps1 -WhatIf 必须只读、不写文件、不删 node_modules。
#
# 运行：
#     powershell -NoProfile -ExecutionPolicy Bypass -File tools\test-uninstall-whatif.ps1
#
# 背景：旧脚本没有 -WhatIf 参数，而 -RemoveNodeModules 是不可撤销的删除；
# 预览应能安全地告诉用户「会删掉整个 node_modules，而不只是这个插件」。
$ErrorActionPreference = 'Stop'

$repo = Split-Path $PSScriptRoot -Parent
$profileDir = Join-Path ([System.IO.Path]::GetTempPath()) ("zf-uninstall-whatif-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $profileDir | Out-Null
$failed = 0

function Check([string]$name, [bool]$ok, [string]$detail = '') {
  if ($ok) { Write-Host "  PASS $name $detail" }
  else { Write-Host "  FAIL $name  $detail"; $script:failed++ }
}

try {
  $pkg = Join-Path $profileDir 'package.json'
  $original = '{"name":"demo-profile","dependencies":{"dsh-client-ui-zero-friction":"link:../plugin","left-pad":"1.0.0"},"dsh":{"profile":{"bundles":["dsh-client-ui-zero-friction","other-bundle"]}}}'
  [System.IO.File]::WriteAllText($pkg, $original, (New-Object System.Text.UTF8Encoding($false)))
  $nm = Join-Path $profileDir 'node_modules\dsh-client-ui-zero-friction'
  New-Item -ItemType Directory -Force -Path $nm | Out-Null
  [System.IO.File]::WriteAllText((Join-Path $nm 'package.json'), '{"name":"dsh-client-ui-zero-friction"}')
  [System.IO.File]::WriteAllText((Join-Path $profileDir 'pnpm-lock.yaml'), "lockfileVersion: '9.0'`n")

  $output = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repo 'uninstall.ps1') `
    -ProfileDir $profileDir -RemoveNodeModules -WhatIf 2>&1
  $code = $LASTEXITCODE
  $text = ($output | Out-String)
  $content = [System.IO.File]::ReadAllText($pkg)

  Check '-WhatIf 退出码为 0' ($code -eq 0) "exit=$code"
  Check '-WhatIf 不改 package.json 内容' ($content -eq $original)
  Check '-WhatIf 不创建 .uninstall-backup' (-not (Test-Path (Join-Path $profileDir '.uninstall-backup')))
  Check '-WhatIf -RemoveNodeModules 不删 node_modules' (Test-Path $nm)
  Check '-WhatIf 不删 pnpm-lock.yaml' (Test-Path (Join-Path $profileDir 'pnpm-lock.yaml'))
  Check '-WhatIf 说明会删除整个 node_modules（不只是插件）' ($text -match '整个 node_modules')
}
finally {
  Remove-Item $profileDir -Recurse -Force -ErrorAction SilentlyContinue
}

if ($failed -gt 0) {
  Write-Host ""
  Write-Host "失败 $failed 项"
  exit 1
}
Write-Host ""
Write-Host "全部通过"
exit 0
