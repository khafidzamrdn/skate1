# Tahap 5 — Skatepark Pertama dan Challenge

Dokumen ini menjelaskan skatepark pertama, sistem challenge, collectible,
checkpoint, HUD, dan verifikasi Tahap 5.

Status: **Tahap 5 selesai secara fungsional.** Verifikasi otomatis ada di
`tests/stage5_systems_test.gd`. Sensasi bermain, alur park, dan keterbacaan HUD
tetap perlu dicoba manual di scene uji dan di perangkat Android.

Tahap 5 tidak mengubah fisika Tahap 2, animasi/kamera Tahap 3, atau trik/ragdoll
Tahap 4. Semua sistem baru membaca event yang sudah ada.

## 1. File

| File | Tanggung jawab |
|---|---|
| `scenes/maps/skatepark_01.tscn` | Skatepark pertama: geometri, landmark, target, collectible, checkpoint, manager |
| `scripts/world/challenge_definition.gd` | Resource data challenge (spot/trick), validasi, dan teks objektif |
| `scripts/world/challenge_base.gd` | State, timer, start zone, cooldown, dan sinyal challenge |
| `scripts/world/spot_challenge.gd` | Challenge mencapai sejumlah area spot |
| `scripts/world/trick_challenge.gd` | Challenge mengumpulkan poin dari `TrickScoreSystem` |
| `scripts/world/challenge_manager.gd` | Satu challenge aktif, reward, hitungan shard/checkpoint |
| `scripts/world/collectible.gd` | Shard low-poly yang berputar, memantul, dan bisa diambil |
| `scripts/world/checkpoint.gd` | Titik spawn aman untuk tombol reset |
| `scripts/ui/challenge_hud.gd` | Panel challenge, statistik, dan pesan |
| `scripts/ui/stage5_debug_display.gd` | Telemetri scene uji Tahap 5 |
| `resources/challenges/spot_plaza_run.tres` | Definisi Spot Challenge |
| `resources/challenges/trick_funbox_line.tres` | Definisi Trick Challenge |
| `scenes/tests/stage5_gameplay_test.tscn` | Scene bermain Tahap 5 |
| `tests/stage5_systems_test.gd` | Test challenge, shard, checkpoint, peta, dan scene |

## 2. Struktur scene

```text
Stage5GameplayTest (Node3D)
├── Skatepark                      # instances skatepark_01.tscn
│   ├── WorldEnvironment
│   ├── Sun
│   ├── Geometry                   # plaza, runway, kicker, funbox, rail, bank, wall
│   ├── Landmarks                  # arch, tower, trees, rocks
│   ├── ChallengeTargets           # tiga ring target Spot Challenge
│   ├── Challenges
│   │   ├── SpotChallenge
│   │   └── TrickChallenge
│   ├── Collectibles               # enam Sky Shard
│   ├── Checkpoints                # dua checkpoint
│   ├── SpawnPoint
│   └── ChallengeManager
├── Player
├── CinematicCamera
├── TouchControls
├── TrickUI/TrickGesturePad
├── TrickFeedback
├── ChallengeHUD
└── DebugUI/DebugLabel
```

`skatepark_01.tscn` tidak berisi pemain atau kamera. Dengan begitu peta bisa
dipakai ulang oleh scene uji lain atau oleh boot utama pada tahap berikutnya.
`stage5_gameplay_test.tscn` yang menggabungkan peta dengan pemain, kamera, dan
UI.

## 3. Alur challenge

```text
Pemain masuk StartZone
        ↓
ChallengeManager.start_challenge()
        ↓ (hanya satu challenge aktif)
ChallengeBase.start()
        ├── SpotChallenge  → target Area3D → progress
        └── TrickChallenge → TrickScoreSystem → progress
        ↓
completed / failed(time_up)
        ↓
ChallengeManager menghitung reward dan meneruskan ke HUD
```

Challenge yang sedang aktif dibatalkan bila pemain memulai challenge lain.
Challenge yang gagal memiliki `retry_cooldown` sebelum bisa dimulai lagi.

### Menambah challenge

1. Buat resource `ChallengeDefinition` baru di `resources/challenges/`.
2. Tambahkan node `SpotChallenge` atau `TrickChallenge` di `Challenges`.
3. Isi `definition` dan `StartZone` (Area3D + CollisionShape3D).
4. Untuk spot challenge, isi `target_paths` ke Area3D target.
5. Manager menemukan challenge otomatis lewat grup `challenge`.

Tidak perlu mengubah manager atau HUD.

## 4. Spot Challenge — Plaza Shard Run

- Target: tiga ring, yaitu Arch, Rail, dan Funbox Deck.
- Waktu: 45 detik.
- Satu target hanya dihitung sekali per percobaan.
- Target tetap memantau pemain, tetapi hanya dihitung saat state `ACTIVE`.
- Reward: 300 poin.

Target memakai `Area3D` dengan `collision_mask = 2` (layer pemain). Tidak ada
raycast atau query tambahan.

## 5. Trick Challenge — Funbox Line

- Target: 600 poin dari trik.
- Waktu: 50 detik.
- Poin diambil dari sinyal `TrickScoreSystem.trick_scored`, sehingga combo dan
  aturan skor Tahap 4 tetap berlaku.
- Trick gagal tidak menambah poin.
- Reward: 400 poin.

Challenge ini menemukan `TrickScoreSystem` lewat grup `trick_score_system`
secara deferred, jadi urutan spawn pemain dan peta tidak menjadi masalah.

## 6. Collectible — Sky Shard

- Enam shard ditempatkan di sepanjang alur park.
- Visual dibuat dari kode (`PrismMesh` + `TorusMesh`), tanpa aset eksternal.
- Berputar dan memantul ringan; proses berhenti setelah diambil.
- Satu shard hanya bisa diambil sekali.
- `reset_collectible()` tersedia untuk pengujian atau sesi baru.
- Manager menghitung jumlah shard yang diambil.

## 7. Checkpoint

- Dua checkpoint: **Plaza Gate** dan **Funbox Deck**.
- Saat disentuh, `SkateboardController.set_spawn_transform()` diperbarui.
- Tombol reset (`R`) mengembalikan pemain ke checkpoint terakhir.
- Checkpoint bersifat one-shot agar sinyal tidak berulang.
- Recovery otomatis setelah ragdoll tetap memakai alur Tahap 4. Respawn penuh
  berbasis checkpoint adalah bagian Tahap 8.

## 8. HUD

`ChallengeHUD` menampilkan:

- nama dan jenis challenge aktif,
- progres (`2 / 3` untuk spot, poin untuk trick),
- sisa waktu,
- jumlah Sky Shard,
- challenge selesai dan career score,
- checkpoint aktif,
- pesan sementara saat challenge mulai, selesai, gagal, shard diambil, atau
  checkpoint aktif.

Teks diperbarui 10 kali per detik, bukan setiap frame, agar hemat di Android.
HUD hanya membaca sinyal manager; tidak ada aturan gameplay di UI.

## 9. Scene pengujian dan kontrol

```bash
godot --path . res://scenes/tests/stage5_gameplay_test.tscn
```

| Tombol | Fungsi |
|---|---|
| `W` | Push |
| `S` | Rem |
| `A` / `D` | Belok |
| `Space` | Prep trik |
| `1`–`6` | Enam trik inti |
| `R` | Reset ke checkpoint terakhir |

Di perangkat sentuh, gunakan tombol arah/push/brake, flick pad untuk trik, dan
kendarai ring untuk memulai challenge.

Alur uji yang disarankan:

1. Dari spawn, jalan ke ring kuning untuk memulai **Plaza Shard Run**.
2. Sentuh Arch, Rail, dan Funbox Deck sebelum timer habis.
3. Ambil shard di sepanjang jalan.
4. Masuk ring kuning kedua untuk memulai **Funbox Line**.
5. Lakukan trik sampai 600 poin.
6. Sentuh checkpoint lalu tekan `R` untuk memastikan spawn berpindah.

## 10. Verifikasi otomatis

```bash
godot --headless --path . --import
godot --headless --path . --script res://tests/stage5_systems_test.gd
```

Test Tahap 5 mencakup:

- validasi definisi spot/trick dan teks objektif,
- collectible: visual, pengambilan sekali, sinyal, reset,
- checkpoint: aktivasi, update spawn, reset pemain, one-shot,
- spot challenge: resolusi target, progres, anti-duplikat, selesai, timeout,
- trick challenge: poin sebelum start diabaikan, akumulasi, selesai,
- manager: penemuan node, satu challenge aktif, cancel, reward, shard,
  checkpoint, reset sesi,
- peta: geometri, landmark, target, challenge, shard, checkpoint, spawn,
- scene: pemain di permukaan, kamera membingkai pemain, HUD terhubung,
- dokumentasi dan versi proyek.

Test Tahap 0–4 tetap dijalankan sebagai regresi.

## 11. Performa Android

- Tidak ada mesh atau tekstur eksternal; semua primitif low-poly.
- Target dan start zone hanya `Area3D` dengan sphere sederhana.
- Collectible memakai satu `Area3D` per shard; tidak ada rigid body.
- Challenge timer hanya berjalan saat challenge aktif.
- HUD diperbarui 10 Hz.
- Tidak ada alokasi node per frame selama gameplay normal.
- Manager hanya melakukan pencarian grup sekali secara deferred.

## 12. Batasan Tahap 5

Belum termasuk:

- Save permanen, unlock, dan progression (Tahap 8).
- Respawn otomatis ke checkpoint setelah ragdoll (Tahap 8).
- Grind dan lip trick (Tahap 4/6).
- Challenge lanjutan, leaderboard, dan hadiah kosmetik.
- Dunia open-world dan streaming region (Tahap 6).
- Audio, musik, dan ambience (Tahap 7).
- Menu, pause, pengaturan grafis, dan UI final.
- Pengujian performa di perangkat Android fisik.
