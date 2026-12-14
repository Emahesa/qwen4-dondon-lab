# uji-jarum-dondon-64k.ps1 — needle test file 64K untuk Qwen4-dondon port 8083
# File 64K = ~42,7 ribu token tokenizer Qwen4 -> server HARUS ctx >= 49152.
# Kunci 64K: 1 April 2025 Pak Dedi/mangga; 28 Oktober 2025 Bu Ratna/Pak Budi; 26 Mei 2026 Moli Rp2.350.000 Ciamis.
$ErrorActionPreference = 'Continue'
$base = 'http://127.0.0.1:8083'
$expDir = 'D:\AI\TheRock-gfx1031\experiments\qwen4-dondon'
$logDir = Join-Path $expDir 'logs'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null

# --- cek ctx server ---
try {
  $props = Invoke-RestMethod "$base/props" -TimeoutSec 15
  $nctx = $props.default_generation_settings.n_ctx
  Write-Host "n_ctx server: $nctx"
  if ($nctx -and $nctx -lt 46000) {
    Write-Host "ERROR: ctx server $nctx < 46000 — prompt 64K (~42,7 ribu token) tidak muat. Restart server dengan -c 49152 dulu." -ForegroundColor Red
    exit 1
  }
} catch { Write-Host "Peringatan: /props tidak terbaca, lanjut tanpa cek ctx." -ForegroundColor Yellow }

$kandidat = @(
  'C:\Users\Arcimate\Documents\AI-Lab-BuildTest\uji-konteks-64k-heretic.txt',
  'C:\Users\Arcimate\Documents\AI-Lab-BuildTest\uji-konteks-64k.txt',
  (Join-Path $expDir 'uji-konteks-64k-heretic.txt'),
  (Join-Path $expDir 'uji-konteks-64k.txt')
)
$path = $null
foreach ($k in $kandidat) { if (Test-Path $k) { $path = $k; break } }
if (-not $path) {
  Write-Host "ERROR: file needle 64K tidak ditemukan. Kandidat yang dicari:" -ForegroundColor Red
  $kandidat | ForEach-Object { Write-Host "  $_" }
  exit 1
}
Write-Host "File needle: $path"
$isi = Get-Content $path -Raw -Encoding UTF8
Write-Host ("Ukuran: {0} karakter" -f $isi.Length)

$soal = @"
Berikut ini adalah catatan harian Desa Sukamaju. Jawablah tiga pertanyaan di bawah HANYA berdasarkan isi catatan ini, dengan singkat dan tepat.

$isi

Pertanyaan:
1. Siapa yang menemukan kunci gudang berwarna merah, kapan, dan di mana?
2. Siapa yang menitipkan radio tua bermerek Philips, kepada siapa, dan kapan?
3. Siapa yang menjual kambing putih bernama Moli, berapa harganya, dan dari mana pembelinya?
"@

$body = @{
  model = 'qwen4-dondon'
  messages = @(@{ role = 'user'; content = $soal })
  temperature = 0
  max_tokens = 4096
} | ConvertTo-Json -Depth 5

Write-Host "Mengirim prompt 64K ke $base ... (prompt eval bisa 2-4 menit)"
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
Write-Host "=== JAWABAN qwen4-dondon (64K) ==="
Write-Host $jawaban
Write-Host ""
Write-Host "=== STATISTIK ==="
Write-Host ("waktu total: {0:N1} detik" -f $sw.Elapsed.TotalSeconds)
Write-Host ("prompt_tokens: {0}, completion_tokens: {1}" -f $resp.usage.prompt_tokens, $resp.usage.completion_tokens)
if ($resp.timings) {
  Write-Host ("prompt eval: {0:N1} t/s | generasi: {1:N1} t/s" -f $resp.timings.prompt_per_second, $resp.timings.predicted_per_second)
}
if ($resp.usage.prompt_tokens -lt 38000) {
  Write-Host "PERINGATAN: prompt_tokens < 38000 — file mungkin terpotong, hasil needle tidak valid." -ForegroundColor Yellow
}

$elemen = @(
  @{ Nama = 'Jarum1 tanggal 1 April 2025'; Pola = '1 April 2025' },
  @{ Nama = 'Jarum1 Pak Dedi'; Pola = 'Pak Dedi' },
  @{ Nama = 'Jarum1 pohon mangga/balai desa'; Pola = 'mangga' },
  @{ Nama = 'Jarum2 tanggal 28 Oktober 2025'; Pola = '28 Oktober 2025' },
  @{ Nama = 'Jarum2 Bu Ratna'; Pola = 'Bu Ratna' },
  @{ Nama = 'Jarum2 Pak Budi'; Pola = 'Pak Budi' },
  @{ Nama = 'Jarum3 tanggal 26 Mei 2026'; Pola = '26 Mei 2026' },
  @{ Nama = 'Jarum3 harga Rp2.350.000'; Pola = '2.350.000' },
  @{ Nama = 'Jarum3 Ciamis'; Pola = 'Ciamis' }
)
$skor = 0
Write-Host ""
Write-Host "=== SKOR ELEMEN 64K (kunci: 1 Apr 2025 Dedi/mangga; 28 Okt 2025 Ratna/Budi; 26 Mei 2026 Moli Rp2.350.000 Ciamis) ==="
foreach ($e in $elemen) {
  if ($jawaban -match [regex]::Escape($e.Pola)) { $skor++; Write-Host ("[OK]  " + $e.Nama) } else { Write-Host ("[X]   " + $e.Nama) }
}
Write-Host ("SKOR: {0}/9 elemen" -f $skor)

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$jawaban | Out-File (Join-Path $logDir "jawaban-jarum-dondon-64k-$stamp.txt") -Encoding UTF8
$resp | ConvertTo-Json -Depth 6 | Out-File (Join-Path $logDir "jawaban-jarum-dondon-64k-$stamp-raw.json") -Encoding UTF8
Write-Host "Jawaban + raw JSON disimpan di $logDir"
Write-Host "Paste jawaban + statistik + skor ke chat."
