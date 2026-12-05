# Project Structure & Coding Conventions

Dokumen ini menjelaskan struktur folder, penamaan, dan batas tanggung jawab
modul Project Skate. Tujuannya agar kode tetap modular, mudah dicari, dan tidak
mencampur banyak tanggung jawab dalam satu script.

## 1. Struktur folder

```text
res://
├── PROJECT_PLAN.md            # visi dan tahapan
├── README.md                  # penjelasan proyek
├── project.godot              # konfigurasi Godot
├── docs/                      # dokumentasi
├── scenes/                    # scene (.tscn)
│   ├── core/                  # boot dan scene utama
│   ├── characters/            # karakter dan mantel
│   ├── skateboard/            # papan dan komponennya
│   ├── player/                # player lengkap dengan fisika
│   ├── camera/                # rig kamera
│   ├── maps/                  # peta dan area
│   ├── tests/                 # scene uji/preview
│   └── ui/                    # scene UI
├── scripts/                   # kode proyek (.gd)
│   ├── core/                  # service dan bootstrap
│   ├── player/                # controller, fisika, animasi, mantel, config
│   ├── skateboard/            # referensi komponen dan offset papan
│   ├── camera/                # follow, collision, zoom, dan shake kamera
│   ├── world/                 # challenge, collectible, checkpoint, streaming, dan lingkungan
│   └── ui/                    # debug display dan kontrol touchscreen
├── resources/                 # resource konfigurasi (.tres)
│   ├── challenges/            # definisi Spot/Trick Challenge
│   ├── player/                # parameter mantel
│   └── skateboard/            # parameter fisika papan
├── assets/                    # aset visual
│   ├── characters/
│   │   └── materials/
│   ├── skateboard/
│   │   └── materials/
│   ├── environment/
│   └── ui/
├── audio/
│   ├── music/                 # musik latar
│   ├── sfx/                   # efek suara pendek
│   └── ambience/              # suara lingkungan
├── tests/                     # test headless
└── .github/                   # CI (ditambahkan saat dibutuhkan)
```

Folder yang belum dipakai diberi `.gitkeep` agar struktur tetap terekam di Git.
Jangan membuat folder baru yang belum dibutuhkan tahap saat ini.

## 2. Penamaan

| Jenis | Aturan | Contoh |
|---|---|---|
| Folder | lowercase `snake_case`, plural untuk koleksi | `scripts/player`, `audio/sfx` |
| Script | `snake_case.gd` | `character_controller.gd` |
| Scene | `snake_case.tscn` | `player_character.tscn` |
| Resource | `snake_case.tres` | `player_settings_default.tres` |
| `class_name` | `PascalCase` | `CharacterController` |
| Node | `PascalCase` tanpa spasi | `CameraRig`, `SpawnPoint` |
| Sinyal | `snake_case`, bentuk lampau | `landing_impact`, `state_changed` |
| Konstanta | `UPPER_SNAKE_CASE` | `MAX_SPEED` |
| Variabel privat | awalan `_` | `_current_speed` |
| Material | `M_` | `M_board.tres` |
| Tekstur | `T_` | `T_board_color.png` |
| Mesh statis | `SM_` | `SM_ramp.glb` |
| Mesh skeletal | `SK_` | `SK_character.glb` |
| Musik / SFX / ambience | `MUS_` / `SFX_` / `AMB_` | `AMB_forest_01.ogg` |
| Scene UI | `ui_` atau nama fitur | `ui_pause_menu.tscn` |

Nama root node pada scene mengikuti nama file dalam PascalCase.

## 3. Batas modul

| Modul | Tanggung jawab | Tidak boleh |
|---|---|---|
| `scripts/core` | Bootstrap dan service lintas sistem | Berisi logika level |
| `scripts/player` | Input gerak, state, fisika papan, animasi, mantel, trik | Mengatur UI atau audio global |
| `scripts/skateboard` | Referensi komponen, offset, dan konfigurasi papan | Mengatur input atau state pemain |
| `scripts/camera` | Follow, orbit, zoom, collision, shake kamera | Mengubah state pemain |
| `scripts/world` | Membangun area, collider, spawn, streaming | Menyimpan progres pemain |
| `scripts/ui` | Menampilkan data, kontrol touch, dan input UI | Menjadi sumber kebenaran gameplay |

Aturan komunikasi:

- Gunakan sinyal untuk kejadian (`landing_impact`, `challenge_completed`).
- Gunakan grup untuk pencarian node lintas scene (`board_spawn`, `floor`, `wall`).
- Gunakan `@export` atau resource untuk konfigurasi, bukan nilai ajaib di kode.
- Hindari path node absolut yang rapuh; gunakan referensi yang di-set di scene.

Panduan ukuran script: jika sebuah script mulai menangani lebih dari satu dari
input, fisika, animasi, UI, dan audio, pecah menjadi modul terpisah.

## 4. Aset dan performa Android

- Gunakan material dan tekstur sederhana; hindari tekstur 4K.
- Kompresi VRAM ETC2/ASTC sudah aktif di `project.godot`.
- Gunakan LOD untuk mesh besar dan batasi jumlah lampu serta bayangan.
- Collider gameplay memakai bentuk sederhana; trimesh hanya untuk peta statis.
- Audio pendek memakai WAV; musik dan ambience panjang memakai OGG.
- Uji perubahan performa di perangkat target, bukan hanya di desktop.
- Simpan hasil profiling bersama catatan optimasi di tahap 10.

## 5. Dokumentasi

- Perbarui `PROJECT_PLAN.md` jika ruang lingkup atau urutan tahap berubah.
- Catat sistem baru di `docs/` dengan bahasa yang mudah dipahami.
- Setiap tahap berakhir dengan laporan: file yang dibuat, fungsi, dan hasil uji.
- Jangan menulis klaim "lulus" tanpa menjalankan test yang relevan.
