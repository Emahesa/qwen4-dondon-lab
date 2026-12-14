# Generator dokumen uji konteks 90k untuk dondon (tes KV Q4_0 ctx 98304, 13 Des 2026).
# Isi: catatan harian fiktif Desa Sukamaju, 1200 hari sejak 1 Jan 2025.
# Target ~340KB (~89 ribu token tokenizer Qwen4, rasio terukur 3,826 char/token
# dari file 64K: 171.627 char = 44.864 token) — muat di ctx 98304 + ruang jawaban.
# 3 "jarum" BARU (beda dari file 32K/64K) per INDEKS entri: idx 144 (~12%),
# 600 (~50%), 1056 (~88%). Filler TIDAK mengandung kata kunci jarum
# (amplop, sertifikat, genset, sapi perah, Bintang, Garut, Rp14.750.000).
# Kunci jawaban pra-catat ada di uji-jarum-dondon-90k.ps1 + paket-besok-13des.md.
import random
from datetime import date, timedelta

random.seed(20261213)

NAMES_M = ["Dedi", "Budi", "Agus", "Joko", "Slamet", "Rudi", "Andi", "Eko", "Fajar",
           "Hendra", "Yusuf", "Tono", "Dadan", "Asep", "Udin", "Rizki", "Bambang",
           "Sutrisno", "Wawan", "Iwan"]
NAMES_F = ["Ratna", "Sari", "Dewi", "Maya", "Lestari", "Putri", "Ayu", "Nina", "Rina",
           "Sinta", "Wati", "Yuni", "Tuti", "Endang", "Susi", "Fitri", "Lilis",
           "Dian", "Rosa", "Tania"]
PLACES = ["pasar pagi", "sawah", "kebun", "balai desa", "pos ronda", "warung kopi",
          "masjid", "lapangan", "sungai", "hutan bambu", "kolam ikan", "bukit",
          "terminal", "puskesmas", "sekolah", "pabrik tahu", "penggilingan padi",
          "toko kelontong", "alun-alun", "jembatan kayu"]
ACTS = ["pergi ke {p} untuk membeli pupuk", "pergi ke {p} untuk menjual sayur",
        "pergi ke {p} untuk menghadiri rapat warga", "pergi ke {p} untuk memperbaiki atap",
        "pergi ke {p} untuk mengantar anaknya", "pergi ke {p} untuk memanen padi",
        "pergi ke {p} untuk membersihkan selokan", "pergi ke {p} untuk menanam cabai",
        "pergi ke {p} untuk mengambil air bersih", "pergi ke {p} untuk berlatih sepak bola",
        "pergi ke {p} untuk menjemur gabah", "pergi ke {p} untuk mengurus surat tanah"]
WEATHER = ["cerah", "berawan", "hujan rintik-rintik", "hujan deras", "mendung",
           "panas terik", "gerimis", "berangin", "sejuk"]
SECOND = [
    "Hasil panen hari ini {n} kilogram dan langsung dibawa ke pasar.",
    "Ada {n} warga yang hadir dan rapat berlangsung selama dua jam.",
    "Harga gabah hari ini Rp{n} per kilogram di tingkat petani.",
    "Sebanyak {n} karung pupuk dibagikan kepada kelompok tani.",
    "Kegiatan gotong royong diikuti {n} orang dari tiga dusun.",
    "Perbaikan jalan sepanjang {n} meter selesai dikerjakan minggu ini.",
    "Sebanyak {n} bibit pohon dibagikan untuk ditanam di pekarangan.",
    "Iuran warga bulan ini terkumpul Rp{n} untuk kas desa.",
]
BARANG = ["sayur", "padi", "singkong", "pisang", "kelapa", "kayu bakar", "bambu", "beras"]
BENDA = ["pagar bambu", "jembatan kecil", "atap balai", "pintu masjid", "pompa air"]
THIRD = [
    "Menjelang sore, {n} karung {barang} diangkut ke {p} oleh warga.",
    "Pada sore hari, {name} dan tetangganya memperbaiki {benda} di {p}.",
    "Menjelang malam, {n} keluarga berkumpul di {p} untuk acara syukuran.",
    "Siang harinya, {name} menjual {n} ikat {barang} di {p}.",
    "Setelah itu, {name} mengantarkan {n} bungkus makanan ke {p}.",
]
FOURTH = [
    "Cuaca {w2} pada malam hari membuat warga lebih awal pulang ke rumah.",
    "Anak-anak bermain di {p} sampai menjelang magrib.",
    "Suara azan dari masjid terdengar sampai ke ujung dusun.",
    "Jalan menuju {p} sudah diperbaiki sehingga mudah dilalui kendaraan.",
    "Listrik di sekitar {p} sempat padam selama satu jam pada malam hari.",
]
MONTHS_ID = ["Januari", "Februari", "Maret", "April", "Mei", "Juni", "Juli",
             "Agustus", "September", "Oktober", "November", "Desember"]

# Jarum per indeks entri (0-based). Tanggal diambil dari entri itu sendiri.
NEEDLE_TEXT = {
    144: "Pada hari itu, Bu Sari menyimpan sebuah amplop cokelat berisi sertifikat tanah di dalam laci meja kantor desa sebelum acara bersih desa.",
    600: "Pada hari itu, Pak Hendra meminjamkan sebuah genset berwarna kuning kepada Pak Yusuf untuk acara pengajian akbar di masjid.",
    1056: "Pada hari itu, Bu Lestari menjual seekor sapi perah bernama Bintang seharga Rp14.750.000 kepada peternak dari Garut.",
}

N_DAYS = 1200
start = date(2025, 1, 1)
lines = []
lines.append("CATATAN HARIAN DESA SUKAMAJU")
lines.append("Catatan kegiatan warga, 1200 hari sejak 1 Januari 2025.")
lines.append("")
for i in range(N_DAYS):
    d = start + timedelta(days=i)
    datestr = f"{d.day} {MONTHS_ID[d.month - 1]} {d.year}"
    w = random.choice(WEATHER)
    name = random.choice(NAMES_M + NAMES_F)
    act = random.choice(ACTS).format(p=random.choice(PLACES))
    second = random.choice(SECOND).format(n=random.randint(5, 480))
    third = random.choice(THIRD).format(
        n=random.randint(3, 120), barang=random.choice(BARANG),
        p=random.choice(PLACES), name=name, benda=random.choice(BENDA))
    fourth = random.choice(FOURTH).format(
        w2=random.choice(WEATHER), p=random.choice(PLACES))
    entry = f"Tanggal {datestr}. Cuaca {w}. {name} {act}. {second} {third} {fourth}"
    if i in NEEDLE_TEXT:
        entry += " " + NEEDLE_TEXT[i]
    lines.append(entry)

text = "\n".join(lines) + "\n"
out = "/home/hatch/workspace/local-ai-lab/uji-konteks-90k.txt"
with open(out, "w", encoding="utf-8") as f:
    f.write(text)

chars = len(text)
words = len(text.split())
print(f"file: {out}")
print(f"entri: {N_DAYS}, karakter: {chars}, kata: {words}")
print(f"estimasi token Qwen4 (chars/3.826): {chars/3.826:.0f}")
print("jarum:")
for idx, v in NEEDLE_TEXT.items():
    d = start + timedelta(days=idx)
    datestr = f"{d.day} {MONTHS_ID[d.month - 1]} {d.year}"
    pos = text.find(v)
    print(f"  idx {idx} ({datestr}): char {pos} ({100*pos/chars:.1f}%) :: {v}")
# validasi: kata kunci jarum hanya muncul di kalimat jarum
for kw in ["amplop", "sertifikat", "genset", "sapi perah", "Bintang", "Garut", "14.750.000"]:
    print(f"  kemunculan '{kw}': {text.count(kw)}")
