# 一键把 Launch Kit 推到 GitHub
#
# 用法（在 PowerShell 里）：
#   .\push-to-github.ps1 -Token ghp_xxxx
#   .\push-to-github.ps1 -Token ghp_xxxx -RepoName my-launch-kit
#   .\push-to-github.ps1 -Token ghp_xxxx -Private
#
# 说明：
#   - Token 需要 repo 权限（经典 token 勾 repo；fine-grained 勾 Contents + Administration 读写）
#   - 仓库已存在时会直接推上去，不会重建
#   - 推送完会把 remote URL 里的 token 去掉，避免明文留在 .git/config

param(
  [Parameter(Mandatory = $true)][string]$Token,
  [string]$RepoName = "launch-kit",
  [switch]$Private
)

$ErrorActionPreference = "Stop"
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path
$h = @{ Authorization = "token $Token"; "User-Agent" = "launch-kit-push" }

Write-Host "[1/4] 验证 token..."
try {
  $me = Invoke-RestMethod -Uri "https://api.github.com/user" -Headers $h -TimeoutSec 20
} catch {
  Write-Host "token 无效或没有权限：$($_.Exception.Message)" -ForegroundColor Red
  exit 1
}
Write-Host "      登录账号: $($me.login)" -ForegroundColor Green

Write-Host "[2/4] 检查 / 创建仓库 $RepoName ..."
$exists = $false
try {
  $repo = Invoke-RestMethod -Uri "https://api.github.com/repos/$($me.login)/$RepoName" -Headers $h -TimeoutSec 20
  $exists = $true
  Write-Host "      已存在: $($repo.html_url)" -ForegroundColor Yellow
} catch {
  $exists = $false
}

if (-not $exists) {
  $body = @{
    name        = $RepoName
    private     = [bool]$Private
    description = "一次填完，全渠道发布 —— 28 个渠道的产品发布文案生成器"
    has_issues  = $true
  } | ConvertTo-Json
  try {
    $repo = Invoke-RestMethod -Uri "https://api.github.com/user/repos" -Method Post -Headers $h -Body $body -ContentType "application/json; charset=utf-8" -TimeoutSec 30
    Write-Host "      已创建: $($repo.html_url)" -ForegroundColor Green
  } catch {
    Write-Host "创建仓库失败：$($_.Exception.Message)" -ForegroundColor Red
    exit 1
  }
}

Write-Host "[3/4] 提交并推送..."
Push-Location $dir
try {
  if (-not (Test-Path (Join-Path $dir ".git"))) { git init | Out-Null }
  git add -A
  git -c user.name="launch-kit" -c user.email="noreply@users.noreply.github.com" commit -m "feat: Launch Kit v1 — 28 channels copy generator" 2>&1 | Out-Null
  git branch -M main
  $remoteWithToken = "https://$($me.login):$Token@github.com/$($me.login)/$RepoName.git"
  git remote remove origin 2>$null
  git remote add origin $remoteWithToken
  git push -u origin main 2>&1 | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "git push 失败，退出码 $LASTEXITCODE" }
  # 去掉 token，避免明文留在 .git/config
  git remote set-url origin "https://github.com/$($me.login)/$RepoName.git"
} catch {
  Write-Host "推送失败：$($_.Exception.Message)" -ForegroundColor Red
  Pop-Location
  exit 1
}
Pop-Location

Write-Host "[4/4] 完成" -ForegroundColor Green
Write-Host "      仓库地址: https://github.com/$($me.login)/$RepoName" -ForegroundColor Cyan
Write-Host ""
Write-Host "接下来（可选）：" -ForegroundColor DarkGray
Write-Host "  - 加上话题标签更容易被搜到：github.com/$($me.login)/$RepoName/settings" -ForegroundColor DarkGray
Write-Host "  建议标签：indie-hackers, launch, product-hunt, developer-tools, chinese" -ForegroundColor DarkGray
