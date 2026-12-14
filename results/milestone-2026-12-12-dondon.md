# Milestone — Local AI Lab: Qwen4-35B-A3B-dondon IQ2_XS (12 Des 2026)

Snapshot 12 Des 2026 **16:31 WIB**. Ékspérimén 2-bit anu dibuka deui tina vonis
SKIP 11 Des (carve-out "ékspérimén 2-bit dihaja"), disatujuan Owner 15:20 WIB
("oke atuh cobaan heula"). Hasil samentara: **smoke PASS, needle 9/9 dua kali,
offload pinuh kabukti eksplisit**. A/B coding + GSM8K + mmproj can dijalankeun —
vonis ahir can ditutup. Sumber: hasil ukur langsung (log server, script smoke,
script jarum) — lain estimasi vendor, kecuali ditandaan.

## 1. Ringkesan hasil

- Model **kaitchup/Qwen4-35B-A3B-dondon-GGUF, checkpoint IQ2_XS** (base resmi
  Qwen/Qwen4-35B-A3B: 35B total / 3B aktif MoE, ctx native 1M, Apache-2.0;
  kartu HF: on-GPU 9,99 GB, GPQA Diamond 81,8 vs BF16 87,4).
- **Bisa jalan pinuh di RX 6700 XT 12 GB**: 42/42 layer ka GPU, bobot ROCm0
  9.516,78 MiB; token_embd (970 MiB) + Engram (10.986,57 MiB) di CPU_Mapped
  sakumaha direncanakeun. Proses ~10.365 MiB di ctx 49152, device free 1.745 MiB.
- **Recall sampurna di dua level**: file 32K 9/9 (21.908 token) jeung file 64K
  9/9 (44.864 token — konteks >32K token sabenerna). Asup klub 3/3 bareng
  Heretic, Spark, Ling.
- **Gancang**: prompt eval 276–371 t/s, generasi 44–80 t/s gumantung konteks.
  GPU Compute 95–100% pas prompt eval, suhu edge ngan **61°C** (gaming maks
  68°C di kartu ieu) — beban LLM bandwidth-bound, headroom termal gedé.
- **Tanda 2-bit katempo di presisi angka conto**: logika kode bener, tapi
  `fib(50)` ditulis salah (12586232256756000830 vs benerna 12586269025) jeung
  hitungan panggilan rekursi meleset. Bahasa + struktur kuat, angka conto lemah.

## 2. Kronologi poé (12 Des 2026)

- **15:20** Owner nyatujuan ékspérimén; SKIP 11 Des dibuka deui.
- **15:25** Preflight PASS: VRAM 1,3/12,0 GB (Brave ditutup, Edge tetep —
  Muse cicing di dinya), RAM ~20,8 GB bébas, router 7981 pareum, 8083 bébas.
- **15:41** Gate build PASS: b13171 `--list-devices` polos = (none); jeung
  PATH TheRock → ROCm0 kadaptar. Masalahna PATH/HIP deps, lain gfx1031.
- **15:52** Load GAGAL: `compress_ratios has wrong array length; expected 41,
  got 40`. GGUF: block_count 41 (40 trunk + blk.40 ekor MTP, nextn=1) tapi
  compress_ratios ngan 40 entri trunk. Stock llama.cpp ngiket panjang array
  kana block_count → nolak GGUF MTP in-file. Lain download korup.
- **15:59** b12973 GAGAL identik → cek ketat geus aya ti b12973. Kapanggih ogé:
  `-ot` dua kali = deprecated, ngan nilai pamungkas dipaké → wajib wangun
  koma `-ot token_embd.weight=CPU,per_layer_token_embd=CPU`.
- **16:04** **PATCH METADATA RÉNGSÉ + MODEL KAMUAT.** Inspeksi: compress
  [0,0,0,4]×10, recurrent [T,T,T,F]×10; blk.40 boga `indexer.*` → blok QSA →
  entri ka-41 benerna compress=4, recurrent=False. Bedah header
  (`patch-dondon.py`): header +5 byte kaserep padding (data_start angger
  11.006.848), data tensor byte-identical (sha256 57efc716…). Shard1 patched
  di `D:\AI\models\qwen4-dondon-patched\IQ2_XS\`, shard2 hardlink. Asli teu
  kacekel. Load b13171: listening 127.0.0.1:8083.
- **16:05–16:09** Smoke v1: health OK, nabrak di léngkah ringkasan — script
  néangan `uji-konteks-32k.txt`, file lab ngaranna `uji-konteks-32k-heretic.txt`
  (bug script, lain model). Log server: tensor blk.40 diabaikan (ekor MTP,
  sakuduna), fused FA-K/V + depthwise conv teu didukung → dimatikeun.
- **16:12** **Smoke v2 PASS**: aritmatika 99242, paragraf kopi koheren-spesifik,
  kode Fibonacci logika bener (2 detail angka salah, diverifikasi eksekusi),
  ringkasan 4K: 8/9 rentang persis vs file sumber (1 endpoint meleset:
  bungkus 107 vs 111), sadar teks kapotong 26 Feb. Prompt eval 370,8 t/s @4K.
- **16:18** **Needle file 32K: 9/9** — 70,3 dtk, prompt eval 331,4 t/s, gen
  60,0 t/s. Peringatan script "prompt_tokens < 28000" = false alarm threshold
  (kalibrasi tokenizer Qwen3 30.043; tokenizer Qwen4 4,02 char/tok; Bonsai
  file sarua 22.066 token). Konteks efektif ~22K token.
- **16:27** **Needle file 64K: 9/9** di ctx 49152 — 44.864 token, 168,9 dtk,
  prompt eval 276,3 t/s, gen 44,2 t/s. Detail "sebelum acara panen raya" bener.
- **16:29** **Offload eksplisit TERTUTUP** (grep log launcher): 42/42 layer,
  buffer ROCm0/CPU_Mapped/KV sakumaha §3; `truncated = 0` di sakabéh decode.

## 3. Angka terukur

### Memori (ctx 49152, ti log server 16:29 WIB)

| Komponen | MiB | Catetan |
|---|---|---|
| ROCm0 model buffer (bobot GPU) | 9.516,78 | 9,29 GiB — cocok kartu on-GPU 9,99 GB desimal |
| CPU_Mapped token_embd | 970,00 | bf16, override ROCm_Host → fallback CPU |
| CPU_Mapped Engram | 10.986,57 | 10,73 GiB, tabel n-gram IQ4_NL ti shard 2 |
| KV buffer (2 cache: 510,00 + 127,50) | 637,50 | **13,28 KiB/token** — QSA sparse, murah |
| RS (recurrent state) + rotation | 63,09 + 5,16 | |
| Compute ROCm0 | 142,37 | `-b 256 -ub 128` |
| Total proses / device free | ~10.365 / 1.745 | VRAM Task Manager 11,3/12,0 GB @ctx 32768 |

Proyeksi ctx (ti KV terukur): 65536 → proses ~10.577 MiB (aman); 98304 →
~11.002 MiB (mepet jeung desktop 3 monitor); 131072 → ~11.427 MiB (rawan OOM).
n_ctx_train 1.048.576; n_vocab 248.320; n_params 56,38B (kaasup tabel Engram).

### Kurva laju (terukur)

| Konteks | Prompt eval | Generasi |
|---|---|---|
| prompt leutik (~40 tok) | 162–184 t/s | 79,0–80,2 t/s |
| ~4K (3.987 tok) | 370,8 t/s | 71,3 t/s |
| ~22K (21.908 tok) | 331,4 t/s | 60,0 t/s |
| ~45K (44.864 tok) | 276,3 t/s | 44,2 t/s |

### Tés

| Tés | Hasil |
|---|---|
| Smoke v2 (aritmatika/paragraf/kode/ringkasan 4K) | **PASS** — 99242 bener; ringkasan 8/9 rentang persis; kode: logika bener, fib(50) + hitungan panggilan salah |
| Needle file 32K (kunci 14 Mar / 22 Jul / 9 Nov) | **9/9** — 70,3 dtk |
| Needle file 64K (kunci 1 Apr 2025 / 28 Okt 2025 / 26 Mei 2026) | **9/9** — 168,9 dtk |
| Offload | **42/42 layer GPU**, token_embd + Engram CPU sakumaha rencana |
| Termal | Edge 61°C di beban pinuh (gaming maks 68°C; batas junction AMD 110°C) |

Pembanding file sarua: Qwen3-baseline needle 32K 90,8 dtk (2/3), Bonsai
138,3 dtk (2/3, 2,2 t/s). Dondon 70,3 dtk (3/3) — panggancangna di file ieu.

## 4. Patch metadata (bisa diulang)

Masalah: GGUF kaitchup (packaging Dec-7) mawa `block_count=41` tapi
`compress_ratios` + `recurrent_layers` ngan 40 entri trunk; stock llama.cpp
≥b12973 nolak. Solusi anu dipaké: bedah header GGUF di `patch-dondon.py` —
assert pola persis `[0,0,0,4]×10` + `[1,1,1,0]×10` saméméh nulis, tambah
entri ka-41 (compress 4, recurrent False — blk.40 kabukti blok QSA ti tensor
`indexer.*`), tulis deui bagian KV, salin tensor-info verbatim, stream data
tensor byte-identical. Hasil: shard1 patched misah, shard2 hardlink, file
asli utuh. Alternatif anu teu dipaké: ik_llama.cpp (PR #2369 ngadukung MTP
qwen4exp), build source dipatch.

## 5. Vonis samentara + anu can réngsé

**Update 16:44 WIB: A/B coding PASS.** Script `analisis-penjualan.py`
dieksekusi di Kilo, output + `ringkasan.json` cocok persis konci pra-catat
5/5 (Elektronik 5.885.000, ATK 5.035.000, total 10.920.000, Pulpen 135,
Mouse Wireless 525.000, rata-rata 2.730.000). Angka hasil eksekusi bener
kabéh — kontras jeung `fib(50)` smoke anu salah ti ingetan: grounding
eksekusi nutup kelemahan numerik 2-bit. Wengkuan tugas: script hiji file +
JSON (leuwih basajan ti A/B router 11 baris); metadata run (waktu/tok/s/
compact) teu dilaporkeun. Coding agent beurat multi-léngkah can kabukti.

**Geus kabukti:** model 35B MoE 2-bit bisa hirup pinuh di 12 GB kalawan
offload CPU anu direncanakeun; recall sampurna nepi ka 44.864 token; laju
prompt eval pangluhurna di lab pikeun file needle sarua; basa Indonesia kuat;
coding hiji-file kalawan eksekusi nyata PASS.
**Can kabukti:** reasoning/math (GSM8K), vision (mmproj),
recall >45K token (butuh file needle ~90K token di ctx 98304).

**Update ahir 18:10 WIB — ÉKSPERIMÉN RÉNGSÉ, VONIS: SIMPEN STANDALONE.**
GSM8K lokal (CoArena maintenance): **97/100** (aritmetika 100/100; 1 salah
baca soal, 2 beda interpretasi), 2,4–2,9 dtk/soal. Vision mmproj ctx 16384:
transkripsi screenshot Formation Analysis West Ham **100% akurat** (19 baris
tabel + header, diverifikasi baris per baris jeung gambar asli); modalitas
video ogé kadeteksi. Kaputusan Owner: dondon **disimpen salaku spesialis
standalone port 8083** (reasoning + dokumen panjang + vision — hiji-hijina
model vision di lab); integrasi router ditunda (butuh upgrade b13171 +
retest 11 model). Shard1 original disimpen. Parkir: tes video, needle
>45K token, MTP, full GSM8K (±0,9 jam). Sanggeus ieu: router b12774
dihurungkeun deui pikeun pagawéan harian.
**Kelemahan katempo:** presisi angka conto (fib(50) salah) — aturan lab
"ulah percaya angka model tanpa eksekusi" tetep wajib.
Kaputusan ahir (dipaké harian / ékspérimén wungkul / dipicen + bébaskeun
~33 GB disk) sanggeus A/B + GSM8K + mmproj. Integrasi router = patanyaan
misah (router b12774 can ngadukung qwen4exp; upgrade router = resiko regresi
11 model) — kaputusan sanggeus vonis A/B.

## 6. File & script

- Model asli: `D:\AI\models\qwen4-dondon\IQ2_XS\` (2 shard) + `mmproj-BF16.gguf`
- Model patched (anu dipaké): `D:\AI\models\qwen4-dondon-patched\IQ2_XS\`
- Binary: `D:\AI\TheRock-gfx1031\llama-b13171\bin\` (PATH TheRock wajib)
- Script: `D:\AI\TheRock-gfx1031\experiments\qwen4-dondon\` —
  `start-dondon.ps1` (ctx ayeuna 49152), `uji-dondon-v2.ps1`,
  `uji-jarum-dondon.ps1`, `uji-jarum-dondon-64k.ps1`, `patch-dondon.py`, `logs\`
- Catetan ékspérimén: `~/workspace/local-ai-lab/eksperimen-dondon-2026-12-12.md`
- Tugas A/B salajengna: `~/workspace/local-ai-lab/tugas-ab-dondon.md`
  (kunci verifikasi geus kacatet saméméh run)
- Handoff: `~/workspace/local-ai-lab/handoff-2026-12-12-dondon.md`

## 6. Panutup (12 Des 2026, 18:14 WIB)

Ékspérimén dondon **ditutup** kalawan sakabéh tahap PASS:

| Tahap | Hasil |
|---|---|
| Load + offload | 42/42 layer GPU, header patch, 61°C |
| Smoke | PASS (fib(50) salah ti ingetan — catetan) |
| Needle 32K / 64K | 9/9 / 9/9 (44.864 token) |
| A/B coding (Kilo) | PASS one-shot, 0 compact, 50,6 t/s |
| GSM8K lokal | 97/100 (aritmetika 100/100) |
| Vision mmproj | 100% akurat, terverifikasi baris per baris |

**Vonis Owner:** simpen **standalone 8083**, mode default **teks**
(reasoning + dokumen panjang); vision cadangan lokal, vision harian via
cloud. Integrasi router ditunda. Kaayaan ahir: server teks hirup ctx 49152
(18:13 WIB), dashboard Local AI Lab geus diperbarui, router b12774 siap
dihurungkeun deui keur pagawéan harian. Parkir: GSM8K pembanding model
router, tes video, needle >45K token, full GSM8K.

Dondon mimitian poé salaku vonis SKIP 11 Des; nutup poé salaku pemegang
tilu kursi anu kamari kosong di lab: reasoning terukur, recall dokumen
panjang, jeung mata lokal.
