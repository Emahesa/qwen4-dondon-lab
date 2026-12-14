# uji-gsm8k-lokal.ps1 - GSM8K trial lokal untuk qwen4-dondon (tanpa CoArena)
# Ambil N soal dari test set GSM8K resmi (openai/grade-school-math),
# kirim ke 127.0.0.1:8083, skor dari angka akhir (####), catat waktu per soal.
param(
  [int]$N = 20,
  [int]$Offset = 0
)
$ErrorActionPreference = 'Stop'
$dir = 'D:\AI\TheRock-gfx1031\experiments\qwen4-dondon'
$data = Join-Path $dir 'gsm8k-test.jsonl'
if (-not (Test-Path $data)) {
  Write-Host 'Unduh test.jsonl GSM8K resmi...'
  Invoke-WebRequest -Uri 'https://raw.githubusercontent.com/openai/grade-school-math/master/grade_school_math/data/test.jsonl' -OutFile $data
}
$rows = Get-Content $data | Select-Object -Skip $Offset -First $N | ForEach-Object { $_ | ConvertFrom-Json }
function Get-FinalNumber([string]$text) {
  if ([string]::IsNullOrWhiteSpace($text)) { return $null }
  $m = [regex]::Matches($text, '####\s*\$?(-?[\d,]*\.?\d+)')
  if ($m.Count -gt 0) { return ($m[$m.Count-1].Groups[1].Value -replace ',','') }
  $m2 = [regex]::Matches($text, '-?\d[\d,]*\.?\d*')
  if ($m2.Count -gt 0) { return ($m2[$m2.Count-1].Value -replace ',','') }
  return $null
}
$results = @(); $correct = 0; $totalSec = 0.0
$i = 0
foreach ($r in $rows) {
  $i++
  $gold = Get-FinalNumber $r.answer
  $prompt = "Solve the following math problem. Show brief reasoning, then end your reply with a line in exactly this format: #### <final number>`n`n$($r.question)"
  $body = @{
    model = 'qwen4-dondon'
    messages = @(@{ role='user'; content=$prompt })
    temperature = 0
    max_tokens = 2048
  } | ConvertTo-Json -Depth 6
  $sw = [System.Diagnostics.Stopwatch]::StartNew()
  $resp = Invoke-RestMethod -Uri 'http://127.0.0.1:8083/v1/chat/completions' -Method Post -ContentType 'application/json' -Body $body -TimeoutSec 600
  $sw.Stop()
  $msg = $resp.choices[0].message
  $text = $msg.content
  if ([string]::IsNullOrWhiteSpace($text)) { $text = $msg.reasoning_content }
  $pred = Get-FinalNumber $text
  $ok = ($null -ne $pred) -and ([double]$pred -eq [double]$gold)
  if ($ok) { $correct++ }
  $sec = $sw.Elapsed.TotalSeconds; $totalSec += $sec
  $outTok = $resp.usage.completion_tokens
  Write-Host ("[{0}/{1}] {2} gold={3} pred={4} {5:N1}s out={6}tok" -f $i,$N, $(if($ok){'BENAR'}else{'SALAH'}), $gold, $pred, $sec, $outTok)
  $results += [pscustomobject]@{ n=$i; gold=$gold; pred=$pred; correct=$ok; seconds=[math]::Round($sec,2); out_tokens=$outTok; question=$r.question; reply=$text }
}
$avg = $totalSec / $N
Write-Host ''
Write-Host ("SKOR: {0}/{1} = {2:P0}" -f $correct,$N,($correct/$N))
Write-Host ("Rata-rata {0:N1} detik/soal | ekstrapolasi 100 soal {1:N0} menit | full 1319 {2:N1} jam" -f $avg, ($avg*100/60), ($avg*1319/3600))
$ts = Get-Date -Format 'yyyyMMdd-HHmmss'
$out = Join-Path $dir "logs\gsm8k-lokal-$ts.json"
$results | ConvertTo-Json -Depth 6 | Set-Content -Path $out -Encoding UTF8
Write-Host "Detail tersimpan: $out"
