# start-dondon-vision-v2.ps1 - Qwen4-dondon + mmproj vision, port 8083
param([int]$Ctx = 16384)
$ErrorActionPreference = 'Stop'
$expDir = 'D:\AI\TheRock-gfx1031\experiments\qwen4-dondon'
$logDir = Join-Path $expDir 'logs'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$ts = Get-Date -Format 'yyyyMMdd-HHmmss'
$log = Join-Path $logDir "qwen4-dondon-vision-8083-$ts.log"
$env:PATH = "D:\AI\TheRock-gfx1031\venv\Lib\site-packages\_rocm_sdk_core\bin;D:\AI\TheRock-gfx1031\venv\Lib\site-packages\_rocm_sdk_libraries\bin;D:\AI\TheRock-gfx1031\llama-b13171\bin;$env:PATH"
Write-Host "Start dondon VISION ctx=$Ctx port=8083 log=$log"
& 'D:\AI\TheRock-gfx1031\llama-b13171\bin\llama-server.exe' `
  -m 'D:\AI\models\qwen4-dondon-patched\IQ2_XS\Qwen4-35B-A3B-dondon-IQ2_XS-00001-of-00002.gguf' `
  --mmproj 'D:\AI\models\qwen4-dondon\mmproj-BF16.gguf' `
  -ot token_embd.weight=CPU,per_layer_token_embd=CPU `
  -dev ROCm0 -ngl 99 -fa on --jinja `
  -c $Ctx -ctk q8_0 -ctv q8_0 -np 1 -b 128 -ub 64 `
  --host 127.0.0.1 --port 8083 --alias qwen4-dondon `
  --temp 0.7 --top-p 0.95 --top-k 20 --min-p 0 `
  --log-file $log
