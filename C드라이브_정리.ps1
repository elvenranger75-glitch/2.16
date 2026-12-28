# C 드라이브 용량 점검 + 안전 정리 스크립트
# 사용법 (PowerShell을 "관리자 권한으로 실행"한 뒤):
#   1) 점검만 (아무것도 지우지 않음):  powershell -ExecutionPolicy Bypass -File .\C드라이브_정리.ps1
#   2) 임시파일 정리까지:              powershell -ExecutionPolicy Bypass -File .\C드라이브_정리.ps1 -Clean
# 영상 파일은 절대 자동으로 지우지 않습니다. 목록만 만들어 드립니다.

param([switch]$Clean)

$ErrorActionPreference = 'SilentlyContinue'
$report = Join-Path ([Environment]::GetFolderPath('Desktop')) 'C드라이브_점검결과.txt'
$out = New-Object System.Collections.Generic.List[string]
function Log($t) { Write-Host $t; $out.Add($t) }
function GB($b) { '{0:N2} GB' -f ($b / 1GB) }
function FolderSize($p) { (Get-ChildItem $p -Recurse -Force -File | Measure-Object Length -Sum).Sum }

$drive = Get-PSDrive C
$freeBefore = $drive.Free
Log "===== C 드라이브 점검 ($(Get-Date -Format 'yyyy-MM-dd HH:mm')) ====="
Log "사용 중: $(GB $drive.Used) / 남은 공간: $(GB $drive.Free)"
Log ""

# 1. 사용자 폴더별 용량
Log "[1] 사용자 폴더별 용량 (큰 순서)"
Get-ChildItem $env:USERPROFILE -Directory -Force |
  ForEach-Object { [pscustomobject]@{ Name = $_.Name; Size = FolderSize $_.FullName } } |
  Sort-Object Size -Descending | Select-Object -First 15 |
  ForEach-Object { Log ("  {0,-30} {1}" -f $_.Name, (GB $_.Size)) }
Log ""

# 2. 정리해도 안전한 곳
$safe = [ordered]@{
  '사용자 임시파일 (%TEMP%)'    = $env:TEMP
  '윈도우 임시파일'             = 'C:\Windows\Temp'
  '윈도우 업데이트 다운로드'    = 'C:\Windows\SoftwareDistribution\Download'
  '크롬 캐시'                   = "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Cache"
  '엣지 캐시'                   = "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Cache"
  '캡컷 캐시'                   = "$env:LOCALAPPDATA\CapCut\User Data\Cache"
  '프리미어 미디어 캐시'        = "$env:APPDATA\Adobe\Common\Media Cache Files"
}
Log "[2] 지워도 안전한 임시/캐시 폴더"
$safeTotal = 0
foreach ($k in $safe.Keys) {
  if (Test-Path $safe[$k]) { $s = FolderSize $safe[$k]; $safeTotal += $s; Log ("  {0,-28} {1}" -f $k, (GB $s)) }
}
$rb = (Get-ChildItem 'C:\$Recycle.Bin' -Recurse -Force -File | Measure-Object Length -Sum).Sum
Log ("  {0,-28} {1}  ← 직접 비워주세요" -f '휴지통', (GB $rb))
Log "  → 정리 가능 합계: $(GB $safeTotal)"
Log ""

# 3. 큰 영상 파일 (300MB 이상) - 업로드 끝난 것 확인용
Log "[3] 300MB 이상 영상 파일 (업로드 끝났으면 직접 삭제/이동하세요)"
$videos = Get-ChildItem C:\Users -Recurse -Force -File -Include *.mp4,*.mov,*.mkv,*.avi,*.wmv,*.m4v |
  Where-Object { $_.Length -gt 300MB } | Sort-Object Length -Descending
foreach ($v in $videos) { Log ("  {0,10}  {1:yyyy-MM-dd}  {2}" -f (GB $v.Length), $v.LastWriteTime, $v.FullName) }
Log "  → 영상 $($videos.Count)개, 합계 $(GB (($videos | Measure-Object Length -Sum).Sum))"
Log ""

# 4. 정리 실행 (-Clean 일 때만)
if ($Clean) {
  Log "[4] 임시/캐시 폴더 정리 중..."
  foreach ($k in $safe.Keys) {
    if (Test-Path $safe[$k]) { Get-ChildItem $safe[$k] -Force | Remove-Item -Recurse -Force; Log "  정리함: $k" }
  }
  $after = (Get-PSDrive C).Free
  Log "  → 확보한 공간: $(GB ($after - $freeBefore))  (사용 중인 파일은 건너뜀)"
} else {
  Log "[4] 점검만 했습니다. 정리하려면 -Clean 을 붙여 다시 실행하세요."
}

$out | Out-File $report -Encoding utf8
Write-Host "`n결과가 바탕화면 'C드라이브_점검결과.txt'에 저장됐습니다."
