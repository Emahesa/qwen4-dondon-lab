# Eksperimen Qwen4-35B-A3B-dondon IQ2_XS — Catatan Lab (12–13 Desember 2026)

Catatan teknis eksperimen menjalankan model
[kaitchup/Qwen4-35B-A3B-dondon-GGUF](https://huggingface.co/kaitchup/Qwen4-35B-A3B-dondon-GGUF)
checkpoint IQ2_XS di GPU AMD RX 6700 XT 12 GB (ROCm, Windows 11).
Model dasarnya adalah Qwen/Qwen4-35B-A3B resmi (MoE 35B total, 3B aktif,
konteks native 1M, Apache-2.0). Kartu model menyebut penggunaan GPU 9,99 GB
dan GPQA Diamond 81,8 (BF16: 87,4).

## Berkas dan server

- Shard 1: `Qwen4-35B-A3B-dondon-IQ2_XS-00001-of-00002.gguf` (11,92 GB)
- Shard 2 (tabel Engram IQ4_NL): `Qwen4-35B-A3B-dondon-IQ2_XS-00002-of-00002.gguf` (11,52 GB)
- `mmproj-BF16.gguf` (0,90 GB)
- Server: llama.cpp b13171 build Windows ROCm, port 8083, standalone
  (router dimatikan selama pengujian karena VRAM eksklusif).

## Preflight (12 Desember, 15:25 WIB)

- VRAM terpakai 1,3/12,0 GB; RAM bebas ±20,8 GB; disk D bebas 105,7 GB.
- Tidak ada llama-server berjalan; port 8083 bebas.

## Perintah server (terkoreksi)

```powershell
llama-server.exe `
  -m <shard1-patched>.gguf `
  -ot token_embd.weight=CPU,per_layer_token_embd=CPU `
  -dev ROCm0 -ngl 99 -fa on --jinja `
  -c 49152 -ctk q8_0 -ctv q8_0 -np 1 `
  -b 256 -ub 128 `
  --host 127.0.0.1 --port 8083 --alias qwen4-dondon `
  --temp 1.0 --top-p 0.95 --top-k 20 --min-p 0
```

Catatan koreksi:

- Tata letak 2 shard: tabel Engram ada di shard 2, tidak perlu unduhan terpisah.
- `-ot token_embd.weight=CPU` menghemat 1,02 GB VRAM dan menjadi kunci muatnya model.
- `-ot` dua kali sudah deprecated (hanya nilai terakhir yang dipakai) — wajib bentuk koma.
- PATH harus memuat folder bin TheRock ROCm; tanpa itu `--list-devices`
  menghasilkan `(none)` karena dependensi HIP tidak ditemukan.

Estimasi VRAM awal: proses ±9,9 GB (bobot 9.526 MiB + KV Q8 ±305 MiB +
compute ±250 MiB) terhadap ±10,7 GB bebas.

Tangga cadangan bila OOM: (1) `-c 16384`; (2) `-b 128 -ub 64`;
(3) matikan aplikasi desktop tambahan sementara; (4) offload sebagian expert
ke CPU (pilihan terakhir, mengorbankan kecepatan).

## Jalur build (gate lulus 15:41 WIB)

- Zip `llama-b13171-bin-win-rocm-10.0-x64.zip` diekstrak datar ke folder
  binary sendiri; `--version` menunjukkan 1.1.1-dev build 13171.
- `--list-devices` di shell polos: `(none)`. Dengan PATH TheRock:
  `ROCm0: AMD Radeon RX 6700 XT (12272 MiB, 12130 MiB free)`.
  Penyebabnya murni PATH/dependensi HIP, bukan dukungan gfx1031.
- DLL HIP b12774 dan b13171 identik; `ggml-hip.dll` membesar
  1.131,9 → 1.240,7 MB (kernel Qwen4 ditambahkan).

## Kriteria smoke test

1. `GET /health` OK; log menunjukkan offload penuh (semua layer GPU,
   token_embd 0 MiB VRAM).
2. 347 × 286 = 99242.
3. Paragraf bahasa Indonesia; kode Python pendek; ringkasan prompt ±4K token.
4. Catat layer offload, kecepatan prompt, kecepatan generasi, VRAM.
5. Lulus: tidak OOM di konteks 32K, offload penuh, aritmetika benar,
   generasi ≥25 t/s.

## Error muat 15:52 WIB — akar masalah

```
qwen4exp.attention.compress_ratios has wrong array length; expected 41, got 40
```

GGUF menyatakan `block_count=41` (40 blok trunk + blk.40 ekor MTP,
`nextn_predict_layers=1`), tetapi `compress_ratios` hanya berisi 40 entri
trunk `[0,0,0,4]×10`. Loader llama.cpp mengikat panjang array ke
`block_count` dan menolak GGUF MTP in-file seperti ini. Unduhannya tidak rusak.

- b12973 gagal identik (15:59 WIB) — pemeriksaan ketat sudah ada sejak b12973.
- **Patch metadata selesai dan model termuat (16:04 WIB).** Inspeksi:
  `compress_ratios` INT32 `[0,0,0,4]×10`, `recurrent_layers` BOOL
  `[T,T,T,F]×10`; blk.40 memiliki tensor `indexer.*` sehingga merupakan blok
  QSA. Operasi header di `patch-dondon.py` menambahkan entri ke-41
  (compress 4, recurrent False); header bertambah 5 byte dan terserap padding
  (data_start tetap 11.006.848); data tensor identik byte-per-byte
  (sha256 `57efc716...`). Shard 1 hasil patch disimpan terpisah, shard 2
  di-hardlink, berkas asli tidak disentuh. Model termuat di b13171,
  mendengarkan 127.0.0.1:8083.

## Smoke v1 dan log server (16:09 WIB)

- Script v1 berhenti di langkah ringkasan karena mencari berkas needle dengan
  nama yang salah dan tanpa penjaga Test-Path. Itu bug script, bukan kegagalan model.
- Log server: tensor `blk.40.*` dilaporkan tidak terpakai (ekor MTP, sesuai
  harapan saat MTP mati). Flash Attention fused dan depthwise conv langsung
  tidak didukung lalu dimatikan. Tidak ada OOM.
- Generasi terukur dari timing server: 78,44 / 75,27 / 72,91 / 70,19 t/s.
- VRAM 11,3/12,0 GB pada konteks 32K.

## Smoke v2 (16:12 WIB) — lulus dengan catatan kualitas

- Aritmetika **99242 benar**, generasi 80,2 t/s.
- Paragraf kopi: bahasa Indonesia koheren dan spesifik, generasi 79,6 t/s.
- Kode Fibonacci: struktur dan logika benar, tetapi detail angka contoh salah —
  `fib(50)` ditulis 12586232256756000830 (benarnya 12586269025) dan hitungan
  panggilan rekursi meleset. Tanda khas kuantisasi 2-bit: bahasa dan struktur
  kuat, presisi angka contoh lemah. Aturan lab: angka yang dinyatakan model
  tidak dipercaya tanpa eksekusi.
- Ringkasan 4K (prompt 3.987 token): 8/9 rentang persis terhadap berkas sumber,
  satu endpoint meleset (maksimum 107 vs 111). Model benar mencatat kutipan
  berakhir 26 Februari. Prompt eval **370,8 t/s**, generasi 71,3 t/s.

## Hasil terukur

- **Needle berkas 32K: 9/9** (16:18 WIB) — 70,3 detik, prompt_tokens 21.908,
  prompt eval 331,4 t/s, generasi 60,0 t/s. Peringatan script
  "prompt_tokens < 28000" adalah alarm palsu: ambang itu dikalibrasi ke
  tokenizer Qwen3 (30.043 token untuk berkas yang sama); tokenizer Qwen4
  menghasilkan 4,02 karakter/token.
- **Needle berkas 64K: 9/9** (16:27 WIB, konteks 49152) — prompt_tokens 44.864,
  168,9 detik, prompt eval 276,3 t/s, generasi 44,2 t/s. GPU Compute 95–100%
  saat prompt eval, suhu edge hanya 61°C (beban LLM bersifat bandwidth-bound).
- **Kurva kecepatan**: generasi 80,2 t/s (prompt kecil) → 71,3 @4K →
  60,0 @22K → 44,2 @45K. Prompt eval 370,8 @4K → 331,4 @22K → 276,3 @45K.
- **Offload eksplisit tertutup** (16:29 WIB): `offloaded 42/42 layers to GPU`;
  buffer model ROCm0 9.516,78 MiB; token_embd 970,00 MiB CPU_Mapped; Engram
  10.986,57 MiB CPU_Mapped; KV 637,50 MiB @49152 (**13,28 KiB/token**);
  RS 63,09 MiB; rotation 5,16 MiB; compute 142,37 MiB; total proses ±10.365 MiB,
  VRAM bebas 1.745 MiB. n_ctx_train 1.048.576; n_vocab 248.320; n_params 56,38B.
- Proyeksi konteks dari KV terukur: 65536 → ±10.577 MiB (aman);
  98304 → ±11.002 MiB (mepet); 131072 → ±11.427 MiB (rawan OOM).
- **A/B coding lulus** (16:44 WIB): script `analisis-penjualan.py` dieksekusi
  di Kilo Desktop, keluaran dan `ringkasan.json` cocok persis dengan kunci
  pra-catat 5/5 (Elektronik Rp5.885.000, ATK Rp5.035.000, total Rp10.920.000,
  Pulpen 135, Mouse Wireless Rp525.000, rata-rata Rp2.730.000). Eksekusi
  one-shot, 0 compact, generasi tertimbang **50,6 t/s**, waktu server 178,7 detik.
  Lingkup tugas: script satu berkas + JSON; coding agent multi-langkah berat
  belum terbukti.
- **GSM8K lokal 97/100** (17:56 WIB; harness lokal, test.jsonl resmi, zero-shot,
  temperatur 0, 100 soal pertama berurutan). Aritmetika 100/100; tiga selisih
  terhadap kunci: #13 beda interpretasi (titik impas 12 vs tahun laba pertama 13),
  #65 kesalahan membaca soal, #86 beda interpretasi batas inklusif.
  Rata-rata 2,4 detik/soal. Interval kepercayaan Wilson 95%: 91,5–99,0%.
- **Vision lulus 100%** (18:08 WIB): mmproj-BF16 konteks 16384 mentranskripsi
  screenshot Formation Analysis Football Manager; seluruh data terlihat benar
  (header, tab, 8 baris IP, 11 baris OOP), diverifikasi baris per baris
  terhadap gambar asli. Satu selip kesimpulan: atribusi menit 407 ke formasi
  yang salah (kesalahan penalaran, bukan pembacaan).

## Perbandingan baca (tanpa unduhan)

- **boothbooth/Qwen4-35B-A3B-2GB-VRAM-GGUF**: basis sama, shard Engram identik,
  dense requantized Q4_0, penempatan untuk kartu 2 GiB. Untuk RX 6700 XT tidak
  ada kenaikan kualitas dibanding dondon dan penempatan expert di CPU jauh lebih
  lambat. Yang bisa dipinjam: `--load-mode mmap --lazy-mode on`, resep MTP n=2,
  KV Q4_0 untuk ruang konteks.
- **ivanessalingren/Qwen4-35B-A3B-REAP192-MTP-GGUF**: pruning REAP 256→192
  expert/layer. IQ3_XXS dinilai penantang kredibel dan diuji pada tahap 3 di bawah.

## Vonis 12 Desember (18:10 WIB)

**Disimpan sebagai spesialis standalone port 8083** — peran: reasoning/matematika,
recall dokumen panjang, dan vision lokal. Integrasi ke router ditunda karena
membutuhkan upgrade router b12774 → b13171 beserta pengujian ulang seluruh model
router. Shard 1 asli disimpan. Opsi terparkir: uji modalitas video, needle
>45K token, GSM8K penuh 1.319 soal (±0,9 jam).

## Tahap 1 — MTP (13 Desember 2026)

- MTP GPU penuh @konteks 49152: VRAM 12.087/12.272 MiB (bebas 185 MiB) — terlalu mepet.
- Konfigurasi aman: konteks 32768, expert blk.40 (816 MiB) ke CPU, KV draft
  q4_0, `-b 128 -ub 64` → VRAM 11.603 MiB, bebas 669 MiB.
- Hasil: generasi +27,4% / +15,9% / +10,3% (acceptance 88,0% / 76,4% / 71,6%);
  verifikasi lossless GSM8K 20 = 19/20 dengan selisih yang sama persis (#13).
- **Vonis: MTP n=2 tidak layak sebagai bawaan.** Kecepatannya nyata dan lossless,
  tetapi konfigurasi aman memaksa konteks turun 49152 → 32768 dan memindahkan
  beban ke CPU (CPU naik ke 54% selama server MTP berjalan). Default tetap
  launcher teks biasa konteks 49152; launcher MTP disimpan sebagai opsi.

## Tahap 2 — KV Q4_0 dan needle 90K (13 Desember 2026)

- Server konteks 98304 KV q4_0: VRAM 11.676 MiB (bebas 596 MiB).
- **Needle 90K: 9/9** (10:22 WIB) — prompt_tokens 89.673, total 223,0 detik,
  prompt eval 414,0 t/s, generasi 49,4 t/s. Seluruh detail ekstra terverifikasi
  terhadap berkas sumber.
- Vonis: KV Q4_0 tidak merusak recall di 90K token; konteks 98304 aman di 12 GB.
  Recall sempurna kini terbukti di 21,9K / 44,9K / 89,7K token.
  Konfigurasi dokumen panjang resmi: `start-dondon-kvq4.ps1`.
- Pelajaran proses: script PowerShell lab harus murni ASCII — Windows
  PowerShell 5.1 membaca script sebagai ANSI dan satu em-dash UTF-8 saja
  merusak parsing.

## Tahap 3 — REAP192 (13 Desember 2026, dihentikan)

- Header GGUF konsisten (array 41, expert 192) — termuat tanpa patch.
  Bobot GPU 10.688,42 MiB, VRAM bebas 295 MiB @konteks 32768 q8.
- Smoke: aritmetika 99242 benar (69,9 t/s); `fib(50)` benar; generasi
  66,7–69,9 t/s.
- **Kegagalan penentu — menulis terbuka:** thinking ON temperatur 0 tidak
  selesai di 2.048 maupun 8.192 token (content kosong); thinking OFF menghasilkan
  loop degeneratif dan campur bahasa. Pruning REAP merusak kestabilan generasi
  bahasa Indonesia; tugas terstruktur selamat, menulis terbuka runtuh.
- **Vonis: gagal, dihentikan, model dihapus.** Needle/GSM8K/A-B tidak dijalankan
  karena vonis sudah cukup dari smoke. Dondon tetap spesialis tunggal.
