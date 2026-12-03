$ErrorActionPreference = 'Continue'
$chrome = "C:\Program Files\Google\Chrome\Application\chrome.exe"
$src    = "D:\deepseek\game\art-design"
$out    = "D:\deepseek\game\art-design"

function Shot([string]$url, [string]$file) {
  $tmp = Join-Path $env:TEMP ("shot_" + [guid]::NewGuid().ToString('N') + ".png")
  & $chrome --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 `
            --window-size=1920,1080 --screenshot="$tmp" --virtual-time-budget=5000 $url 2>$null | Out-Null
  if (-not (Test-Path $tmp)) { throw "render failed: $url" }
  Move-Item -Force $tmp (Join-Path $out $file)
  $sz = (Get-Item (Join-Path $out $file)).Length
  Write-Output ("  OK  {0,-22} {1,10:N0} bytes" -f $file, $sz)
}

Write-Output "== 人物 =="
$chars = @(
  @('guanyu',      '01-guanyu.png'),
  @('zhaoyun',     '02-zhaoyun.png'),
  @('zhangfei',    '03-zhangfei.png'),
  @('huangzhong',  '04-huangzhong.png'),
  @('zhugeliang',  '05-zhugeliang.png'),
  @('huaxiong',    '06-huaxiong.png')
)
foreach ($c in $chars) {
  Shot ("file:///$($src -replace '\\','/')/characters.html?sheet=" + $c[0]) $c[1]
}

Write-Output "== 场景 =="
$scenes = @(
  @('hulao',   '07-hulao.png'),
  @('altar',   '08-altar.png'),
  @('guandu',  '09-guandu.png'),
  @('luoyang', '10-luoyang.png')
)
foreach ($s in $scenes) {
  Shot ("file:///$($src -replace '\\','/')/scenes.html?sheet=" + $s[0]) $s[1]
}

Write-Output "== 总览 =="
Shot ("file:///$($src -replace '\\','/')/overview.html") 'overview.png'

Write-Output ""
Write-Output "全部完成："
Get-ChildItem $out -Filter '*.png' | Where-Object { $_.Name -notlike '_*' } |
  Sort-Object Name | Select-Object Name, @{n='KB';e={[math]::Round($_.Length/1KB)}} | Format-Table -AutoSize
