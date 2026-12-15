# 离线测试：install.ps1 -WhatIf 必须真的什么都不写。
#
# 运行：
#     powershell -NoProfile -ExecutionPolicy Bypass -File tools\test-install-whatif.ps1
#
# 回归：旧实现会在 -WhatIf 下先创建 .install-backup 并复制 package.json，
# 而且仍然要求 -InstallDir 下有 DSH 自带的 pnpm（没有就抛错）。
$ErrorActionPreference = 'Stop'

$repo = Split-Path $PSScriptRoot -Parent
$profileDir = Join-Path ([System.IO.Path]::GetTempPath()) ("zf-whatif-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $profileDir | Out-Null
$failed = 0

function Check([string]$name, [bool]$ok, [string]$detail = '') {
  if ($ok) { Write-Host "  PASS $name $detail" }
  else { Write-Host "  FAIL $name  $detail"; $script:failed++ }
}

try {
  $pkg = Join-Path $profileDir 'package.json'
  $original = '{"name":"demo-profile","dependencies":{}}'
  [System.IO.File]::WriteAllText($pkg, $original, (New-Object System.Text.UTF8Encoding($false)))
  $before = @(Get-ChildItem -Force $profileDir | ForEach-Object { $_.Name } | Sort-Object) -join ','

  $output = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repo 'install.ps1') `
    -ProfileDir $profileDir -PackagePath $repo -InstallDir (Join-Path $profileDir 'no-dsh-here') -WhatIf 2>&1
  $code = $LASTEXITCODE
  $after = @(Get-ChildItem -Force $profileDir | ForEach-Object { $_.Name } | Sort-Object) -join ','
  $content = [System.IO.File]::ReadAllText($pkg)

  Check '-WhatIf 退出码为 0' ($code -eq 0) "exit=$code"
  Check '-WhatIf 不在 profile 里新建任何文件' ($before -eq $after) "before=[$before] after=[$after]"
  Check '-WhatIf 不改 package.json 内容' ($content -eq $original)
  Check '-WhatIf 不要求 pnpm/node 存在' (($output | Out-String) -match '\[WhatIf\] 跳过 pnpm install')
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
