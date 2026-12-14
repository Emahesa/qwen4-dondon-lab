# uji-dondon-v2.ps1 — smoke test Qwen4-dondon port 8083 (perbaikan v1)
# Perbaikan: cari file konteks dari beberapa nama kandidat, fallback teks sintetis,
# semua jawaban + verdict disimpan ke file log, grep offload dari log server.
$ErrorActionPreference = 'Continue'
$base = 'http://127.0.0.1:8083'
$expDir = 'D:\AI\TheRock-gfx1031\experiments\qwen4-dondon'
$logDir = Join-Path $expDir 'logs'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$ts = Get-Date -Format 'yyyyMMdd-HHmmss'
$outFile = Join-Path $logDir "smoke-v2-$ts.txt"
$lines = New-Object System.Collections.ArrayList
function Log($s) { [void]$lines.Add([string]$s); Write-Host $s }
function SaveLog { $lines | Out-File $outFile -Encoding UTF8 }

Log "=== SMOKE TEST QWEN4-DONDON v2 ($ts) ==="
try {
  $h = Invoke-RestMethod "$base/health" -TimeoutSec 30
  Log ("Health: " + $h.status)
} catch {
  Log "ERROR: /health gagal — server 8083 belum jalan? Jalankan start-dondon.ps1 dulu."
  SaveLog; exit 1
}

# --- grep offload + buffer dari log server terbaru ---
$serverLog = Get-ChildItem (Join-Path $logDir 'qwen4-dondon-8083-*.log') -ErrorAction SilentlyContinue |
  Sort-Object LastWriteTime -Descending | Select-Object -First 1
if ($serverLog) {
  Log ""
  Log "--- Offload/buffer dari log server: $($serverLog.Name) ---"
  $hits = Select-String -Path $serverLog.FullName -Pattern 'offloaded|buffer size|ROCm0 model buffer|CPU model buffer|KV self size|compute buffer|n_layer|unused tensor' -ErrorAction SilentlyContinue
  if ($hits) { $hits | ForEach-Object { Log $_.Line.Trim() } } else { Log "(tidak ada baris offload/buffer yang cocok di log)" }
} else {
  Log "(log server tidak ditemukan di $logDir)"
}

function Ask($nama, $prompt, $maxTok = 4096) {
  Log ""
  Log "=== TES: $nama ==="
  $body = @{ model = 'qwen4-dondon'; messages = @(@{ role = 'user'; content = $prompt }); temperature = 0; max_tokens = $maxTok } | ConvertTo-Json -Depth 5
  $sw = [System.Diagnostics.Stopwatch]::StartNew()
  try {
    $r = Invoke-RestMethod "$base/v1/chat/completions" -Method Post -Body $body -ContentType 'application/json' -TimeoutSec 900
  } catch {
    $sw.Stop(); Log "ERROR tes $nama : $($_.Exception.Message)"; return $null
  }
  $sw.Stop()
  $jawaban = $r.choices[0].message.content
  $reasoning = $r.choices[0].message.reasoning_content
  $rawPath = Join-Path $logDir ("smoke-v2-$ts-$nama.json")
  $r | ConvertTo-Json -Depth 6 | Out-File $rawPath -Encoding UTF8
  Log "--- Jawaban ---"
  Log $jawaban
  if (-not $jawaban -and $reasoning) { Log "(content kosong; reasoning_content ada — max_tokens mungkin kurang)"; Log $reasoning }
  $ptps = $null; $gtps = $null
  if ($r.timings) { $ptps = $r.timings.prompt_per_second; $gtps = $r.timings.predicted_per_second }
  Log ("--- Statistik: prompt_tokens={0} completion_tokens={1} waktu={2:N1} dtk prompt={3:N1} t/s gen={4:N1} t/s ---" -f $r.usage.prompt_tokens, $r.usage.completion_tokens, $sw.Elapsed.TotalSeconds, $ptps, $gtps)
  return [PSCustomObject]@{ Nama = $nama; Jawaban = $jawaban; PromptTok = $r.usage.prompt_tokens; OutputTok = $r.usage.completion_tokens; Detik = [math]::Round($sw.Elapsed.TotalSeconds,1); PromptTPS = $ptps; GenTPS = $gtps }
}

$hasil = @()
$hasil += Ask 'aritmatika' 'Hitung 347 dikali 286. Jawab hanya angkanya saja.'
$hasil += Ask 'paragraf' 'Tulis satu paragraf dalam Bahasa Indonesia tentang manfaat kopi bagi petani di Jawa Barat.'
$hasil += Ask 'kode' 'Tulis fungsi Python untuk menghitung bilangan Fibonacci ke-n dengan memoization, lalu jelaskan singkat cara kerjanya.'

# --- tes ringkasan ~4K: cari file konteks, fallback sintetis ---
$kandidat = @(
  'C:\Users\Arcimate\Documents\AI-Lab-BuildTest\uji-konteks-32k.txt',
  'C:\Users\Arcimate\Documents\AI-Lab-BuildTest\uji-konteks-32k-heretic.txt',
  (Join-Path $expDir 'uji-konteks-32k.txt'),
  (Join-Path $expDir 'uji-konteks-32k-heretic.txt')
)
$teks = $null; $sumber = $null
foreach ($k in $kandidat) { if (Test-Path $k) { $sumber = $k; break } }
if ($sumber) {
  $full = Get-Content $sumber -Raw -Encoding UTF8
  if ($full.Length -gt 16000) { $teks = $full.Substring(0, 16000) } else { $teks = $full }
  Log ""
  Log "Sumber teks ringkasan: $sumber ($($teks.Length) karakter)"
} else {
  Log ""
  Log "PERINGATAN: file uji-konteks-32k tidak ditemukan di kandidat mana pun — pakai teks sintetis untuk tes ringkasan."
  $para = "Desa Sukamaju adalah desa pertanian di Jawa Barat. Warga menanam padi, kopi, dan sayuran. Setiap musim panen, hasil bumi dibawa ke pasar kecamatan. Kelompok tani mengadakan rapat bulanan untuk membahas pupuk dan irigasi. Anak-anak bersekolah di sekolah dasar desa, dan balai desa menjadi pusat kegiatan warga. "
  $sb = New-Object System.Text.StringBuilder
  for ($i = 1; $i -le 45; $i++) { [void]$sb.Append("Catatan ke-$i. " + $para) }
  $teks = $sb.ToString()
}
$hasil += Ask 'ringkasan' "Ringkas teks berikut menjadi 5 poin utama:`n`n$teks" 4096

# --- verdict ---
Log ""
Log "=== RINGKASAN HASIL ==="
$hasil | Where-Object { $_ } | ForEach-Object { Log ("{0}: prompt={1} tok, output={2} tok, {3} dtk, prompt {4:N1} t/s, gen {5:N1} t/s" -f $_.Nama, $_.PromptTok, $_.OutputTok, $_.Detik, $_.PromptTPS, $_.GenTPS) }
$ari = $hasil | Where-Object { $_.Nama -eq 'aritmatika' } | Select-Object -First 1
if ($ari -and $ari.Jawaban -match '99242') { Log "Aritmatika: PASS (99242)" } else { Log "Aritmatika: FAIL — jawaban tidak mengandung 99242" }
$ring = $hasil | Where-Object { $_.Nama -eq 'ringkasan' } | Select-Object -First 1
if ($ring -and $ring.GenTPS -ge 25) { Log ("Kecepatan ringkasan: PASS ({0:N1} t/s >= 25)" -f $ring.GenTPS) } else { Log "Kecepatan ringkasan: periksa manual (gen t/s tidak terbaca atau < 25)" }
Log "Hasil lengkap disimpan: $outFile"
SaveLog
Write-Host ""
Write-Host "SELESAI. Paste blok 'RINGKASAN HASIL' + baris offload/buffer ke chat."
