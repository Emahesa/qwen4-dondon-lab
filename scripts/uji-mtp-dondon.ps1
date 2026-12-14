# uji-mtp-dondon.ps1 - ukur gen dondon MTP vs baseline smoke 12 Des (tanpa MTP)
# Baseline (server timings, smoke v2): aritmetika gen 80,2 t/s | paragraf 79,6 | kode 79,0
# Revisi 12 Des malam: pakai timings.predicted_per_second (apel-ke-apel dengan baseline),
# request pemanasan tidak dihitung, laporkan draft_n/draft_n_accepted dari timings.
$ErrorActionPreference = 'Stop'
function Invoke-Uji([string]$Prompt, [int]$MaxTok = 2048) {
  $body = @{
    model='qwen4-dondon'
    messages=@(@{role='user'; content=$Prompt})
    temperature=0
    max_tokens=$MaxTok
  } | ConvertTo-Json -Depth 6
  return Invoke-RestMethod -Uri 'http://127.0.0.1:8083/v1/chat/completions' -Method Post -ContentType 'application/json' -Body $body -TimeoutSec 600
}
Write-Host 'Pemanasan (tidak dihitung)...'
$null = Invoke-Uji 'Jawab singkat: 2+2 berapa?' 256

$tests = @(
  @{ name='Aritmetika'; baseline=80.2; prompt='Hitung 12345 dikali 8, lalu tambahkan 242. Jawab dengan angka akhirnya saja.' },
  @{ name='Paragraf';   baseline=79.6; prompt='Tulis satu paragraf Bahasa Indonesia tentang budidaya kopi di dataran tinggi Jawa Barat, sekitar 150 kata.' },
  @{ name='Kode';       baseline=79.0; prompt='Tulis fungsi Python untuk menghitung bilangan Fibonacci ke-n dengan memoization, sertakan contoh pemanggilan dan penjelasan singkat kompleksitasnya.' }
)
foreach ($t in $tests) {
  $r = Invoke-Uji $t.prompt
  $gen = $r.timings.predicted_per_second
  $dn = $r.timings.draft_n; $da = $r.timings.draft_n_accepted
  $acc = if ($dn -and $dn -gt 0) { '{0:N1}%' -f (100.0*$da/$dn) } else { 'n/a' }
  $delta = if ($gen) { '{0:+0.0;-0.0}%' -f (100.0*($gen-$t.baseline)/$t.baseline) } else { 'n/a' }
  Write-Host ("{0}: gen {1:N1} t/s (baseline {2} -> {3}) | draft {4}/{5} diterima ({6}) | out {7} token" -f $t.name,$gen,$t.baseline,$delta,$da,$dn,$acc,$r.usage.completion_tokens)
  $txt=$r.choices[0].message.content
  if ([string]::IsNullOrWhiteSpace($txt)) { $txt=$r.choices[0].message.reasoning_content }
  Write-Host ("  awal jawaban: {0}" -f ($txt.Substring(0,[Math]::Min(120,$txt.Length)) -replace "`n",' '))
}
Write-Host ''
Write-Host 'Verifikasi lossless: jalankan GSM8K 20 soal, skor harus tetap 19/20:'
Write-Host '  .\uji-gsm8k-lokal.ps1 -N 20'
Write-Host 'Cek log server untuk baris draft/speculative:'
$log=Get-ChildItem 'D:\AI\TheRock-gfx1031\experiments\qwen4-dondon\logs\qwen4-dondon-mtp-8083-*.log' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if ($log) { Select-String -Path $log.FullName -Pattern 'draft|speculat|accept' | Select-Object -Last 15 | ForEach-Object { $_.Line } }
