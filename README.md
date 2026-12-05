# Project Skate

Game skateboard 3D bergaya **stylized low-poly** dengan suasana alam yang tenang,
cozy, dan bebas dijelajahi. Dibangun dari nol dengan **Godot 4** dan
**GDScript**, untuk **Android kelas menengah**, mode offline single-player.

> **Status: Tahap 2 — Fisika skateboard.**
> Karakter dan papan dari Tahap 1 kini memakai controller fisika: push, rem,
> momentum, carving, pengaruh lereng, dan ground detection. Belum ada trik,
> animasi karakter, kamera final, atau kontrol touchscreen.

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
placeholder, dan kamera. Untuk melihat model Tahap 1, buka
`scenes/tests/character_board_test.tscn`. Untuk mencoba fisika Tahap 2, buka:

```bash
godot --path . res://scenes/tests/skateboard_physics_test.tscn
```

Kontrol uji: `W` push, `S` rem, `A`/`D` belok, `R` reset.

## Struktur

```text
res://
├── PROJECT_PLAN.md        # visi dan rencana Tahap 0–12
├── README.md
├── docs/                  # dokumentasi struktur dan indeks
├── scenes/                # scene (core, characters, skateboard, player, camera, maps, tests, ui)
├── scripts/               # kode (core, player, skateboard, camera, world, ui)
├── resources/             # resource konfigurasi (.tres)
├── assets/                # aset visual (characters, skateboard, environment, ui)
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
godot --headless --path . --script res://tests/stage1_model_test.gd
godot --headless --path . --script res://tests/stage2_physics_test.gd
```

Smoke test memeriksa konfigurasi proyek dan scene boot. Test Tahap 1 memeriksa
struktur rig, material, komponen papan, posisi kaki di atas deck, dan budget
poligon. Test Tahap 2 memeriksa perhitungan fisika, input actions, scene player,
serta integrasi di tanah datar dan lereng.

## Dokumentasi

- [`PROJECT_PLAN.md`](PROJECT_PLAN.md) — visi, fitur, prinsip, dan seluruh tahapan.
- [`docs/PROJECT_STRUCTURE.md`](docs/PROJECT_STRUCTURE.md) — struktur dan standar kode.
- [`docs/STAGE1_MODEL_GUIDE.md`](docs/STAGE1_MODEL_GUIDE.md) — model karakter/papan Tahap 1.
- [`docs/STAGE2_PHYSICS_GUIDE.md`](docs/STAGE2_PHYSICS_GUIDE.md) — fisika skateboard Tahap 2.
- [`docs/README.md`](docs/README.md) — indeks dokumentasi.

## Kredit dan lisensi

Project ini dibangun dari nol dan belum memakai aset atau kode pihak ketiga.
Lisensi kode proyek belum ditetapkan dan perlu diputuskan sebelum rilis publik.
