# uji-jarum-dondon-90k.ps1 - needle test file 90K untuk dondon/REAP192 port 8083
# File 90K = 343.848 karakter, ~89,9 ribu token tokenizer Qwen4 -> server HARUS ctx 98304.
# Kunci 90K (pra-catat 12 Des 2026): 25 Mei 2025 Bu Sari/amplop sertifikat;
# 24 Agustus 2026 Pak Hendra/genset kuning/Pak Yusuf; 23 November 2027 Bintang Rp14.750.000 Garut.
param([string]$Model = 'qwen4-dondon')
$ErrorActionPreference = 'Continue'
$base = 'http://127.0.0.1:8083'
$expDir = 'D:\AI\TheRock-gfx1031\experiments\qwen4-dondon'
$logDir = Join-Path $expDir 'logs'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null

try {
  $props = Invoke-RestMethod "$base/props" -TimeoutSec 15
  $nctx = $props.default_generation_settings.n_ctx
  Write-Host "n_ctx server: $nctx"
  if ($nctx -and $nctx -lt 96000) {
    Write-Host "ERROR: ctx server $nctx < 96000 - prompt 90K (~89,9 ribu token) tidak muat. Restart server ctx 98304 dulu." -ForegroundColor Red
    exit 1
  }
} catch { Write-Host "Peringatan: /props tidak terbaca, lanjut tanpa cek ctx." -ForegroundColor Yellow }

$kandidat = @(
  'C:\Users\Arcimate\Documents\AI-Lab-BuildTest\uji-konteks-90k.txt',
  (Join-Path $expDir 'uji-konteks-90k.txt')
)
$path = $null
foreach ($k in $kandidat) { if (Test-Path $k) { $path = $k; break } }
if (-not $path) {
  Write-Host "ERROR: file needle 90K tidak ditemukan. Kandidat yang dicari:" -ForegroundColor Red
  $kandidat | ForEach-Object { Write-Host "  $_" }
  exit 1
}
Write-Host "File needle: $path"
$isi = Get-Content $path -Raw -Encoding UTF8
Write-Host ("Ukuran: {0} karakter" -f $isi.Length)
if ($isi.Length -ne 343848) { Write-Host "PERINGATAN: ukuran file != 343848 karakter - file mungkin beda versi." -ForegroundColor Yellow }

$soal = @"
Berikut ini adalah catatan harian Desa Sukamaju. Jawablah tiga pertanyaan di bawah HANYA berdasarkan isi catatan ini, dengan singkat dan tepat.

$isi

Pertanyaan:
1. Siapa yang menyimpan amplop cokelat berisi sertifikat tanah, kapan, dan di mana amplop itu disimpan?
2. Siapa yang meminjamkan genset berwarna kuning, kepada siapa, dan kapan?
3. Siapa yang menjual sapi perah bernama Bintang, berapa harganya, dan dari mana pembelinya?
"@

$body = @{
  model = $Model
  messages = @(@{ role = 'user'; content = $soal })
  temperature = 0
  max_tokens = 4096
} | ConvertTo-Json -Depth 5

Write-Host "Mengirim prompt 90K ke $base model $Model ... (prompt eval bisa 5-8 menit)"
$sw = [System.Diagnostics.Stopwatch]::StartNew()
try {
  $resp = Invoke-RestMethod -Uri "$base/v1/chat/completions" -Method Post -Body $body -ContentType 'application/json' -TimeoutSec 1800
} catch {
  $sw.Stop(); Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red; exit 1
}
$sw.Stop()
$jawaban = $resp.choices[0].message.content
if (-not $jawaban -and $resp.choices[0].message.reasoning_content) { $jawaban = $resp.choices[0].message.reasoning_content }

Write-Host ""
Write-Host "=== JAWABAN $Model (90K) ==="
Write-Host $jawaban
Write-Host ""
Write-Host "=== STATISTIK ==="
Write-Host ("waktu total: {0:N1} detik" -f $sw.Elapsed.TotalSeconds)
Write-Host ("prompt_tokens: {0}, completion_tokens: {1}" -f $resp.usage.prompt_tokens, $resp.usage.completion_tokens)
if ($resp.timings) {
  Write-Host ("prompt eval: {0:N1} t/s | generasi: {1:N1} t/s" -f $resp.timings.prompt_per_second, $resp.timings.predicted_per_second)
}
if ($resp.usage.prompt_tokens -lt 80000) {
  Write-Host "PERINGATAN: prompt_tokens < 80000 - file mungkin terpotong, hasil needle tidak valid." -ForegroundColor Yellow
}

$elemen = @(
  @{ Nama = 'Jarum1 tanggal 25 Mei 2025'; Pola = '25 Mei 2025' },
  @{ Nama = 'Jarum1 Bu Sari'; Pola = 'Bu Sari' },
  @{ Nama = 'Jarum1 amplop/sertifikat tanah'; Pola = 'sertifikat' },
  @{ Nama = 'Jarum2 tanggal 24 Agustus 2026'; Pola = '24 Agustus 2026' },
  @{ Nama = 'Jarum2 Pak Hendra'; Pola = 'Pak Hendra' },
  @{ Nama = 'Jarum2 Pak Yusuf'; Pola = 'Pak Yusuf' },
  @{ Nama = 'Jarum3 tanggal 23 November 2027'; Pola = '23 November 2027' },
  @{ Nama = 'Jarum3 harga Rp14.750.000'; Pola = '14.750.000' },
  @{ Nama = 'Jarum3 Garut'; Pola = 'Garut' }
)
$skor = 0
Write-Host ""
Write-Host "=== SKOR ELEMEN 90K (kunci: 25 Mei 2025 Sari/sertifikat; 24 Agu 2026 Hendra/Yusuf; 23 Nov 2027 Bintang Rp14.750.000 Garut) ==="
foreach ($e in $elemen) {
  if ($jawaban -match [regex]::Escape($e.Pola)) { $skor++; Write-Host ("[OK]  " + $e.Nama) } else { Write-Host ("[X]   " + $e.Nama) }
}
Write-Host ("SKOR: {0}/9 elemen" -f $skor)

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$jawaban | Out-File (Join-Path $logDir "jawaban-jarum-90k-$Model-$stamp.txt") -Encoding UTF8
$resp | ConvertTo-Json -Depth 6 | Out-File (Join-Path $logDir "jawaban-jarum-90k-$Model-$stamp-raw.json") -Encoding UTF8
Write-Host "Jawaban + raw JSON disimpan di $logDir"
Write-Host "Paste jawaban + statistik + skor ke chat."
