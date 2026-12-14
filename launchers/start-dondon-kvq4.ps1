# start-dondon-kvq4.ps1 - dondon teks KV Q4_0 ctx besar (tes needle 90K, 13 Des 2026)
# Identik launcher teks biasa kecuali: -ctk q4_0 -ctv q4_0 dan ctx 98304.
# Proyeksi VRAM: KV q8 13,28 KiB/tok -> q4_0 ~6,6 KiB/tok; @98304 KV ~638 MiB
# (vs 637,5 MiB q8 @49152) -> total proses ~10,4 GiB, seaman mode teks biasa.
# Biaya kualitas acuan boothbooth: PPL +0,94% (Q8->Q4 KV). Ukur dari log, jangan percaya proyeksi.
param([int]$Ctx = 98304)
$ErrorActionPreference = 'Stop'
$expDir = 'D:\AI\TheRock-gfx1031\experiments\qwen4-dondon'
$logDir = Join-Path $expDir 'logs'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$ts = Get-Date -Format 'yyyyMMdd-HHmmss'
$log = Join-Path $logDir "qwen4-dondon-kvq4-8083-$ts.log"
$env:PATH = "D:\AI\TheRock-gfx1031\venv\Lib\site-packages\_rocm_sdk_core\bin;D:\AI\TheRock-gfx1031\venv\Lib\site-packages\_rocm_sdk_libraries\bin;D:\AI\TheRock-gfx1031\llama-b13171\bin;$env:PATH"
Write-Host "Start dondon KV Q4_0 ctx=$Ctx port=8083 log=$log"
# 13 Des 2026: -t 4 + prioritas BelowNormal supaya spike CPU prompt eval tidak mengganggu kerja toko
$p = Start-Process 'D:\AI\TheRock-gfx1031\llama-b13171\bin\llama-server.exe' -PassThru -NoNewWindow -ArgumentList @(
  '-m','D:\AI\models\qwen4-dondon-patched\IQ2_XS\Qwen4-35B-A3B-dondon-IQ2_XS-00001-of-00002.gguf',
  '-ot','token_embd.weight=CPU,per_layer_token_embd=CPU',
  '-dev','ROCm0','-ngl','99','-fa','on','--jinja',
  '-c',"$Ctx",'-ctk','q4_0','-ctv','q4_0','-np','1','-b','256','-ub','128','-t','4','-tb','4',
  '--host','127.0.0.1','--port','8083','--alias','qwen4-dondon',
  '--temp','1.0','--top-p','0.95','--top-k','20','--min-p','0',
  '--log-file',$log)
$p.PriorityClass = 'BelowNormal'
Write-Host "PID $($p.Id) prioritas BelowNormal. Ctrl+C di jendela ini tidak menghentikan server; tutup dengan: Stop-Process -Id $($p.Id)"
$p.WaitForExit()
