# Qwen4-35B-A3B-dondon di RX 6700 XT — Catatan Eksperimen

Eksperimen menjalankan model **Qwen4-35B-A3B-dondon IQ2_XS**
([kaitchup/Qwen4-35B-A3B-dondon-GGUF](https://huggingface.co/kaitchup/Qwen4-35B-A3B-dondon-GGUF))
secara lokal di GPU AMD RX 6700 XT 12 GB (ROCm, Windows 11), 12–13 Desember 2026.
Model dasarnya adalah Qwen/Qwen4-35B-A3B resmi (MoE 35B total, 3B aktif,
konteks 1M, Apache-2.0). File model tidak disertakan di repositori ini;
unduh dari tautan Hugging Face di atas.

## Ringkasan hasil

| Pengujian | Hasil |
|---|---|
| Muat model (sesudah patch header) | Berhasil, 42/42 layer ke GPU |
| Needle 32K / 64K / 90K | 9/9 / 9/9 / 9/9 elemen |
| GSM8K lokal (100 soal) | 97/100 |
| A/B coding (Kilo Desktop) | Lulus, 5/5 nilai persis, 0 compact |
| Vision (screenshot Football Manager) | 100% data terlihat benar |
| MTP n=2 | Diukur, dinyatakan tidak layak (VRAM bebas 185 MiB) |
| KV Q4_0 konteks 98304 | Lulus, needle 90K 9/9 |

Kecepatan generasi: 80,2 t/s (prompt kecil) → 60,0 t/s (22K token) →
44,2 t/s (45K token). Prompt eval 276–414 t/s.

## Masalah yang ditemukan dan solusinya

Model gagal dimuat di llama.cpp b13171 dan b12973:

```
qwen4exp.attention.compress_ratios has wrong array length; expected 41, got 40
```

Penyebabnya: GGUF menyatakan `block_count=41` (40 blok trunk + blk.40 sebagai
blok MTP dengan `nextn_predict_layers=1`), tetapi dua array metadata per-layer
hanya berisi 40 entri trunk. llama.cpp memvalidasi kedua array terhadap
`block_count` sehingga menolak file MTP in-file seperti ini. Unduhannya tidak rusak.

Solusinya adalah operasi header GGUF di [`patch-dondon.py`](patch-dondon.py):
tambahkan satu entri ke `compress_ratios` (nilai 4) dan `recurrent_layers`
(nilai False) sehingga keduanya 41 entri. Header bertambah 5 byte dan terserap
padding alignment, sehingga data tensor tetap identik byte-per-byte
(sha256 data tensor `57efc716...`). Shard 2 dipakai apa adanya (hardlink).

```powershell
python patch-dondon.py Qwen4-35B-A3B-dondon-IQ2_XS-00001-of-00002.gguf Qwen4-35B-A3B-dondon-IQ2_XS-00001-of-00002-patched.gguf
```

## Konfigurasi yang terverifikasi

- llama.cpp **b13171** build Windows ROCm (binary di folder sendiri; PATH harus
  memuat folder bin TheRock ROCm agar perangkat ROCm0 terdeteksi).
- Server teks (default): konteks 49152, KV q8_0, `-ot token_embd.weight=CPU,per_layer_token_embd=CPU`
  (bentuk koma; `-ot` dua kali sudah deprecated), offload 42/42 layer,
  buffer model GPU 9.516,78 MiB, KV 13,28 KiB/token, VRAM bebas 1.745 MiB.
- Dokumen panjang: konteks 98304, KV q4_0 (`launchers/start-dondon-kvq4.ps1`).
- Vision: mmproj-BF16, konteks 16384 (cadangan lokal; kebutuhan vision utama
  memakai model cloud).

## Isi repositori

- `patch-dondon.py` — operasi header GGUF (semua pola di-assert sebelum menulis).
- `launchers/` — PowerShell: teks KV Q4_0, MTP (terukur, tidak layak), vision.
- `scripts/` — harness uji: smoke, needle 32K/64K/90K, GSM8K lokal, vision, MTP,
  generator file needle 90K.
- `results/` — catatan eksperimen lengkap dan milestone (bahasa Indonesia).

Semua script PowerShell murni ASCII (Windows PowerShell 5.1 membaca script
sebagai ANSI; satu em-dash saja merusak parsing).

## Catatan metode

- Skor vonis dihitung dari field `content` saja; skor berbasis reasoning
  dilaporkan terpisah sebagai diagnostik.
- Harness pengukuran independen dari model yang diuji — model tidak pernah
  diminta mengukur dirinya sendiri.
- Kecepatan prompt dan generasi dilaporkan terpisah.
- Needle dibuktikan mencapai model lewat `prompt_tokens` sebelum skor dinilai.
