# uji-vision-dondon-v2.ps1 - tes vision mmproj dondon: deskripsi + transkripsi teks/angka
param(
  [Parameter(Mandatory=$true)][string]$Gambar,
  [string]$Prompt = 'Jelaskan gambar ini secara detail. Transkripsikan semua teks dan angka yang terlihat persis seperti aslinya. Lalu sebutkan kesimpulan utama dari gambar ini.'
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path $Gambar)) { throw "Gambar tidak ditemukan: $Gambar" }
$ext = [IO.Path]::GetExtension($Gambar).ToLower()
$mime = switch ($ext) { '.png' {'image/png'} '.jpg' {'image/jpeg'} '.jpeg' {'image/jpeg'} '.webp' {'image/webp'} default { throw "Format tidak didukung: $ext" } }
$b64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($Gambar))
$body = @{
  model = 'qwen4-dondon'
  messages = @(@{
    role = 'user'
    content = @(
      @{ type='text'; text=$Prompt },
      @{ type='image_url'; image_url=@{ url="data:$mime;base64,$b64" } }
    )
  })
  temperature = 0
  max_tokens = 4096
} | ConvertTo-Json -Depth 8
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$resp = Invoke-RestMethod -Uri 'http://127.0.0.1:8083/v1/chat/completions' -Method Post -ContentType 'application/json' -Body $body -TimeoutSec 900
$sw.Stop()
$msg = $resp.choices[0].message
$text = $msg.content
if ([string]::IsNullOrWhiteSpace($text)) { $text = $msg.reasoning_content }
Write-Host "=== JAWABAN MODEL ==="
Write-Host $text
Write-Host ''
Write-Host ("Waktu {0:N1}s | prompt_tokens {1} | completion_tokens {2}" -f $sw.Elapsed.TotalSeconds, $resp.usage.prompt_tokens, $resp.usage.completion_tokens)
$ts = Get-Date -Format 'yyyyMMdd-HHmmss'
$out = "D:\AI\TheRock-gfx1031\experiments\qwen4-dondon\logs\vision-$ts.json"
[pscustomobject]@{ gambar=$Gambar; prompt=$Prompt; jawaban=$text; detik=[math]::Round($sw.Elapsed.TotalSeconds,2); usage=$resp.usage } |
  ConvertTo-Json -Depth 8 | Set-Content -Path $out -Encoding UTF8
Write-Host "Detail tersimpan: $out"
