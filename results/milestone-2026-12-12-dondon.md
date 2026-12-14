# Milestone — Qwen4-35B-A3B-dondon IQ2_XS di RX 6700 XT (12 Desember 2026)

Ringkasan hasil eksperimen 2-bit pada model
[kaitchup/Qwen4-35B-A3B-dondon-GGUF](https://huggingface.co/kaitchup/Qwen4-35B-A3B-dondon-GGUF)
checkpoint IQ2_XS (basis resmi Qwen/Qwen4-35B-A3B: MoE 35B total / 3B aktif,
konteks native 1M, Apache-2.0). Seluruh angka berasal dari pengukuran langsung
(log server, script smoke, script needle), bukan estimasi vendor, kecuali
ditandai sebagai proyeksi.

## 1. Ringkasan hasil

- **Berjalan penuh di RX 6700 XT 12 GB**: 42/42 layer ke GPU, buffer bobot
  ROCm0 9.516,78 MiB; token_embd (970 MiB) dan Engram (10.986,57 MiB) di
  CPU_Mapped sesuai rencana. Total proses ±10.365 MiB pada konteks 49152,
  VRAM bebas 1.745 MiB.
- **Recall sempurna di tiga skala**: needle berkas 32K 9/9 (21.908 token),
  64K 9/9 (44.864 token), dan 90K 9/9 (89.673 token, KV Q4_0 konteks 98304).
- **Cepat**: prompt eval 276–414 t/s; generasi 44–80 t/s bergantung konteks.
  Suhu edge GPU hanya 61°C pada beban penuh (beban LLM bersifat bandwidth-bound).
- **GSM8K lokal 97/100** dengan aritmetika 100/100.
- **Vision 100% akurat** pada transkripsi screenshot padat, terverifikasi baris
  per baris terhadap gambar asli.
- **Tanda 2-bit terlihat pada presisi angka contoh**: logika kode benar, tetapi
  `fib(50)` ditulis salah dari ingatan (12586232256756000830 vs 12586269025).
  Bahasa dan struktur kuat; angka contoh lemah. Aturan lab: angka model tidak
  dipercaya tanpa eksekusi.

## 2. Kronologi (12 Desember 2026)

- **15:25** Preflight lulus: VRAM 1,3/12,0 GB, RAM bebas ±20,8 GB,
  port 8083 bebas.
- **15:41** Gate build lulus: b13171 tanpa PATH TheRock menghasilkan `(none)`;
  dengan PATH TheRock perangkat ROCm0 terdaftar. Masalahnya PATH/dependensi HIP,
  bukan dukungan gfx1031.
- **15:52** Muat model gagal: `compress_ratios has wrong array length;
  expected 41, got 40`. GGUF menyatakan block_count 41 (40 trunk + blk.40 ekor
  MTP) tetapi `compress_ratios` hanya 40 entri trunk. llama.cpp mengikat
  panjang array ke block_count sehingga menolak GGUF MTP in-file. Bukan unduhan rusak.
- **15:59** b12973 gagal identik. Temuan tambahan: `-ot` dua kali deprecated —
  wajib bentuk koma `-ot token_embd.weight=CPU,per_layer_token_embd=CPU`.
- **16:04** **Patch metadata selesai, model termuat.** Inspeksi:
  `compress_ratios` `[0,0,0,4]×10`, `recurrent_layers` `[T,T,T,F]×10`;
  blk.40 memiliki tensor `indexer.*` sehingga merupakan blok QSA. Operasi
  header (`patch-dondon.py`) menambahkan entri ke-41 (compress 4, recurrent
  False); header bertambah 5 byte dan terserap padding (data_start tetap
  11.006.848); data tensor identik byte-per-byte (sha256 `57efc716...`).
  Shard 1 hasil patch disimpan terpisah, shard 2 di-hardlink, berkas asli utuh.
- **16:12** **Smoke v2 lulus**: aritmetika 99242 benar; paragraf bahasa
  Indonesia koheren; kode Fibonacci berlogika benar dengan dua detail angka
  salah; ringkasan 4K mencapai 8/9 rentang persis. Prompt eval 370,8 t/s @4K.
- **16:18** **Needle berkas 32K: 9/9** — 70,3 detik, prompt eval 331,4 t/s,
  generasi 60,0 t/s. Peringatan ambang prompt_tokens pada script adalah alarm
  palsu (kalibrasi tokenizer Qwen3; tokenizer Qwen4 menghasilkan 4,02
  karakter/token).
- **16:27** **Needle berkas 64K: 9/9** pada konteks 49152 — 44.864 token,
  168,9 detik, prompt eval 276,3 t/s, generasi 44,2 t/s.
- **16:29** **Offload eksplisit tertutup**: 42/42 layer ke GPU; rincian buffer
  pada bagian 3; `truncated = 0` pada seluruh decode.
- **16:44** **A/B coding lulus**: script dieksekusi di Kilo Desktop dan seluruh
  nilai cocok persis dengan kunci pra-catat (5/5), one-shot, 0 compact,
  generasi tertimbang 50,6 t/s.
- **17:56** **GSM8K lokal 97/100** (aritmetika 100/100; satu kesalahan membaca
  soal, dua beda interpretasi).
- **18:08** **Vision 100% akurat** pada seluruh data terlihat.
- **18:10** **Vonis: disimpan sebagai spesialis standalone port 8083** —
  reasoning/matematika, recall dokumen panjang, vision lokal. Integrasi router
  ditunda (membutuhkan upgrade router beserta pengujian ulang seluruh model router).

## 3. Angka terukur

### Memori (konteks 49152, log server)

| Komponen | MiB | Catatan |
|---|---|---|
| Buffer model ROCm0 (bobot GPU) | 9.516,78 | 9,29 GiB |
| CPU_Mapped token_embd | 970,00 | BF16, sesuai rencana offload |
| CPU_Mapped Engram | 10.986,57 | 10,73 GiB, tabel n-gram IQ4_NL dari shard 2 |
| Buffer KV (510,00 + 127,50) | 637,50 | **13,28 KiB/token** |
| RS (recurrent state) + rotation | 63,09 + 5,16 | |
| Compute ROCm0 | 142,37 | `-b 256 -ub 128` |
| Total proses / VRAM bebas | ±10.365 / 1.745 | |

Proyeksi konteks dari KV terukur: 65536 → ±10.577 MiB (aman);
98304 → ±11.002 MiB (mepet); 131072 → ±11.427 MiB (rawan OOM).
n_ctx_train 1.048.576; n_vocab 248.320; n_params 56,38B (termasuk tabel Engram).

### Kurva kecepatan (terukur)

| Konteks | Prompt eval | Generasi |
|---|---|---|
| Prompt kecil (±40 token) | 162–184 t/s | 79,0–80,2 t/s |
| ±4K (3.987 token) | 370,8 t/s | 71,3 t/s |
| ±22K (21.908 token) | 331,4 t/s | 60,0 t/s |
| ±45K (44.864 token) | 276,3 t/s | 44,2 t/s |
| ±90K (89.673 token, KV Q4_0) | 414,0 t/s | 49,4 t/s |

### Pengujian

| Pengujian | Hasil |
|---|---|
| Smoke v2 | **Lulus** — 99242 benar; ringkasan 8/9 rentang persis; kode berlogika benar, `fib(50)` salah dari ingatan |
| Needle 32K / 64K / 90K | **9/9 / 9/9 / 9/9** |
| Offload | **42/42 layer GPU**; token_embd + Engram di CPU sesuai rencana |
| A/B coding (Kilo Desktop) | **Lulus** — 5/5 nilai persis, one-shot, 0 compact, 50,6 t/s |
| GSM8K lokal | **97/100** — aritmetika 100/100 |
| Vision mmproj | **100% akurat**, terverifikasi baris per baris |
| Termal | Edge 61°C pada beban penuh |

## 4. Patch metadata (dapat diulang)

Masalah: GGUF menyatakan `block_count=41` tetapi `compress_ratios` dan
`recurrent_layers` hanya 40 entri trunk; llama.cpp menolaknya. Solusi yang
dipakai: operasi header GGUF di `patch-dondon.py` — assert pola persis
`[0,0,0,4]×10` dan `[1,1,1,0]×10` sebelum menulis, tambahkan entri ke-41
(compress 4, recurrent False; blk.40 terbukti blok QSA dari tensor `indexer.*`),
tulis ulang bagian KV, salin tensor-info apa adanya, dan alirkan data tensor
identik byte-per-byte. Hasil: shard 1 hasil patch terpisah, shard 2 hardlink,
berkas asli utuh. Alternatif yang tidak dipakai: ik_llama.cpp (mendukung MTP
qwen4exp) dan build sumber yang dipatch.

## 5. Vonis dan tindak lanjut

**Sudah terbukti:** model MoE 35B kuantisasi 2-bit dapat berjalan penuh di
12 GB dengan offload CPU yang direncanakan; recall sempurna hingga 89.673
token; bahasa Indonesia kuat; coding satu berkas dengan eksekusi nyata lulus;
reasoning matematika 97/100; vision lokal akurat.

**Kelemahan terlihat:** presisi angka contoh (`fib(50)` salah dari ingatan) —
aturan "angka model tidak dipercaya tanpa eksekusi" tetap wajib.

**Konfigurasi resmi:**

- Teks (bawaan): konteks 49152, KV q8_0.
- Dokumen panjang: konteks 98304, KV q4_0 (`start-dondon-kvq4.ps1`).
- Vision: mmproj-BF16, konteks 16384 (cadangan lokal).
- MTP n=2 terukur +10–27% dan lossless, tetapi dinyatakan tidak layak sebagai
  bawaan (VRAM mepet pada konfigurasi GPU penuh; konfigurasi aman memaksa
  konteks turun dan memindahkan beban ke CPU).

**Terparkir:** uji modalitas video, GSM8K penuh 1.319 soal (±0,9 jam),
integrasi router (membutuhkan upgrade router beserta pengujian ulang seluruh
model router).

## 6. Berkas dan script

- Model asli: 2 shard IQ2_XS + `mmproj-BF16.gguf` (unduh dari Hugging Face).
- Model hasil patch: shard 1 hasil `patch-dondon.py` + shard 2 hardlink.
- Binary: llama.cpp b13171 build Windows ROCm (PATH TheRock wajib).
- Repositori ini: `patch-dondon.py`, `launchers/` (teks KV Q4_0, MTP, vision),
  `scripts/` (smoke, needle 32K/64K/90K, GSM8K lokal, vision, MTP, generator
  needle 90K), `results/` (catatan ini dan catatan eksperimen lengkap).
