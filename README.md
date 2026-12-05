# Project Skate

Game skateboard 3D bergaya **stylized low-poly** dengan suasana alam yang tenang,
cozy, dan bebas dijelajahi. Dibangun dari nol dengan **Godot 4** dan
**GDScript**, untuk **Android kelas menengah**, mode offline single-player.

> **Status: Tahap 0 — Foundation.**
> Belum ada gameplay. Tahap ini hanya menyiapkan repository, dokumentasi,
> struktur folder, konfigurasi dasar, dan scene boot minimal yang bisa
> diverifikasi.

## Visi

Project Skate menghadirkan pengalaman skateboard yang menenangkan: menjelajahi
alam terbuka, menemukan skate spot tersembunyi, dan menikmati momentum tanpa
tekanan kompetisi yang agresif.

Arah rasa:

- Ketenangan alam dan eksplorasi seperti *Sky: Children of the Light*.
- Rasa fisika, momentum, dan trik skateboard seperti *Skate 3*.

Tidak ada aset, desain, atau konten berhak cipta yang disalin dari game tersebut.

## Platform

| Aspek | Keputusan |
|---|---|
| Platform utama | Android kelas menengah |
| Engine | Godot 4.7 |
| Bahasa | GDScript |
| Dimensi | 3D |
| Renderer | Mobile |
| Visual | Stylized low-poly |
| Orientasi | Landscape |
| Mode rilis pertama | Offline, single-player |

## Menjalankan

Prasyarat: Godot **4.7** (atau versi 4.x yang kompatibel).

```bash
godot --path .
```

Atau buka `project.godot` di Godot Editor lalu tekan **F5**. Scene boot saat ini
adalah `scenes/core/main.tscn` yang berisi environment, cahaya, ground
placeholder, dan kamera.

## Struktur

```text
res://
├── PROJECT_PLAN.md        # visi dan rencana Tahap 0–12
├── README.md
├── docs/                  # dokumentasi struktur dan indeks
├── scenes/                # scene (core, characters, camera, maps, ui)
├── scripts/               # kode (core, player, camera, world, ui)
├── assets/                # aset visual (characters, environment, ui)
├── audio/                 # music, sfx, ambience
├── tests/                 # smoke test headless
└── .github/               # CI (ditambahkan saat dibutuhkan)
```

Detail konvensi folder, penamaan, dan batas modul ada di
[`docs/PROJECT_STRUCTURE.md`](docs/PROJECT_STRUCTURE.md).

## Verifikasi

```bash
godot --headless --path . --import
godot --headless --path . --script res://tests/smoke_test.gd
```

Smoke test memeriksa nama proyek, scene boot, renderer mobile, orientasi,
physics 60 Hz, folder audio, dan file dokumentasi.

## Dokumentasi

- [`PROJECT_PLAN.md`](PROJECT_PLAN.md) — visi, fitur, prinsip, dan seluruh tahapan.
- [`docs/PROJECT_STRUCTURE.md`](docs/PROJECT_STRUCTURE.md) — struktur dan standar kode.
- [`docs/README.md`](docs/README.md) — indeks dokumentasi.

## Kredit dan lisensi

Project ini dibangun dari nol dan belum memakai aset atau kode pihak ketiga.
Lisensi kode proyek belum ditetapkan dan perlu diputuskan sebelum rilis publik.
