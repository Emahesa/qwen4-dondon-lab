# start-dondon-mtp.ps1 - dondon teks + MTP draft-mtp n=2 (KONFIGURASI TERBUKTI 13 Des 2026)
# Hasil Tahap 1: gen +10-27% (102,1/92,3/87,1 t/s), acceptance 72-88%, GSM8K 20 tetap 19/20 (lossless).
# Kunci VRAM: blk.40 experts (816 MiB) di CPU via -ot utama; draft KV q4_0; -b128 -ub64.
# Terukur @ctx32768: VRAM total 11.603 MiB (bebas 669 MiB). Varian -Ctx 49152: bebas diperkirakan ~457 MiB.
param([int]$Ctx = 32768, [int]$DraftN = 2)
$ErrorActionPreference = 'Stop'
$expDir = 'D:\AI\TheRock-gfx1031\experiments\qwen4-dondon'
$logDir = Join-Path $expDir 'logs'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$ts = Get-Date -Format 'yyyyMMdd-HHmmss'
$log = Join-Path $logDir "qwen4-dondon-mtp-8083-$ts.log"
$env:PATH = "D:\AI\TheRock-gfx1031\venv\Lib\site-packages\_rocm_sdk_core\bin;D:\AI\TheRock-gfx1031\venv\Lib\site-packages\_rocm_sdk_libraries\bin;D:\AI\TheRock-gfx1031\llama-b13171\bin;$env:PATH"
Write-Host "Start dondon MTP ctx=$Ctx draft-n=$DraftN port=8083 log=$log"
& 'D:\AI\TheRock-gfx1031\llama-b13171\bin\llama-server.exe' `
  -m 'D:\AI\models\qwen4-dondon-patched\IQ2_XS\Qwen4-35B-A3B-dondon-IQ2_XS-00001-of-00002.gguf' `
  -ot "blk.40.ffn_.*_exps=CPU,token_embd.weight=CPU,per_layer_token_embd=CPU" `
  -dev ROCm0 -ngl 99 -fa on --jinja `
  -c $Ctx -ctk q8_0 -ctv q8_0 -np 1 -b 128 -ub 64 `
  --spec-type draft-mtp --spec-draft-n-max $DraftN `
  --spec-draft-type-k q4_0 --spec-draft-type-v q4_0 `
  --host 127.0.0.1 --port 8083 --alias qwen4-dondon `
  --temp 1.0 --top-p 0.95 --top-k 20 --min-p 0 `
  -v --log-file $log
