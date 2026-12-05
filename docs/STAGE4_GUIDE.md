# Tahap 4 — Trik, Collision, Ragdoll, dan Recovery

Dokumen ini menjelaskan sistem Tahap 4: enam trik inti, input gesture yang ramah
Android, gerak papan di udara, evaluasi pendaratan, collision, ragdoll
sederhana, recovery, serta feedback dan skor modular.

Status: **Tahap 4 selesai secara fungsional**. Verifikasi otomatis ada di
`tests/stage4_systems_test.gd`. Sensasi trik dan ragdoll tetap perlu dicoba
manual di scene uji.

Fisika Tahap 2 tetap menjadi sumber kebenaran. Sistem trik tidak membangun ulang
fisika, steering, atau ground detection. Semua aksi hanya memakai hook kecil
pada `SkateboardController` (`launch()`, `freeze_movement()`,
`restore_visual_basis()`) dan memutar node visual.

## 1. File

| File | Tanggung jawab |
|---|---|
| `scripts/tricks/trick_definition.gd` | Resource data satu trik dan enam factory default |
| `scripts/tricks/trick_catalog.gd` | Daftar id default dan lookup trik |
| `scripts/tricks/landing_evaluator.gd` | Aturan pendaratan bersih / imperfect / gagal |
| `scripts/tricks/trick_controller.gd` | State machine trik, landing, fall, dan recovery |
| `scripts/tricks/trick_score_system.gd` | Skor modular, combo, dan event |
| `scripts/player/fall_ragdoll.gd` | Ragdoll prosedural ringan dan pelepasan papan |
| `scripts/ui/trick_gesture_pad.gd` | Deteksi flick/swipe dan pemetaan arah ke trik |
| `scripts/ui/trick_feedback_ui.gd` | Overlay nama trik, hasil landing, dan skor |
| `scripts/ui/stage4_debug_display.gd` | Telemetri gabungan untuk scene uji |
| `scenes/tests/stage4_gameplay_test.tscn` | Track uji Stage 4 |
| `tests/stage4_systems_test.gd` | Test trik, gesture, landing, collision, fall, skor, scene |

## 2. Integrasi pada player

`scenes/player/skateboard_player.tscn` sekarang berisi:

```text
SkateboardPlayer (CharacterBody3D)
├── CollisionShape3D
├── GroundDetection
├── FallRagdoll            # ragdoll prosedural, aktif hanya saat fall
├── TrickScoreSystem       # skor modular
├── TrickController        # state machine trik + landing + recovery
└── Visual
    ├── Skateboard
    ├── Rider
    ├── RiderAnimator      # pose normal + pose trik
    └── CapeController
```

Alur data:

```text
Input keyboard (1–6) / flick gesture
        ↓
TrickController.request_trick()
        ↓ launch / freeze / visual rotation
SkateboardController (fisika Tahap 2)
        ↓ grounded, landed, velocity
TrickController
        ├── LandingEvaluator → TrickScoreSystem → TrickFeedbackUI
        └── FallRagdoll → recovery → READY
```

Tidak ada sistem input atau fisika kedua. Keyboard dan gesture sama-sama
memanggil `request_trick()` dengan id trik yang sama.

## 3. Daftar trik

| Trik | Id | Skor dasar | Gerak papan | Rider |
|---|---|---:|---|---|
| Ollie | `ollie` | 100 | Pitch naik-turun singkat | Tuck ringan |
| Kickflip | `kickflip` | 250 | Roll +360° | Flick kaki depan |
| Heelflip | `heelflip` | 250 | Roll −360° | Flick kaki belakang |
| Pop Shove-it | `pop_shove_it` | 200 | Yaw 180° | Tetap menghadap depan |
| Frontside 180 | `frontside_180` | 300 | Yaw −180° | Rider yaw −180° |
| Backside 180 | `backside_180` | 300 | Yaw +180° | Rider yaw +180° |

Setiap trik mendefinisikan durasi, kecepatan pop, dorongan maju, easing rotasi,
rotasi papan/rider, dan toleransi pendaratannya sendiri.

### Menambah trik baru

Trik baru cukup didaftarkan tanpa mengubah state machine:

```gdscript
var trick := TrickDefinition.new()
trick.id = &"varial_kickflip"
trick.display_name = "Varial Kickflip"
trick.base_score = 350
trick.duration = 0.76
trick.jump_speed = 4.7
trick.board_yaw_degrees = 180.0
trick.board_roll_degrees = 360.0
trick.rider_pose = TrickDefinition.RiderPose.FLIP
trick_controller.register_trick(trick)
```

Untuk input, tambahkan action baru di `project.godot` lalu daftarkan di
`TRICK_ACTIONS`, atau kirim id lewat gesture pad.

## 4. State machine trik

```text
READY ──request_trick──► TRICK ──landing bersih──► READY
   ▲                        │
   │                        └──landing gagal / balance habis──► FALL
   │                                                                │
   └──────────────── RECOVERY ◄──ragdoll selesai────────────────────┘
```

- `READY` — menerima input trik.
- `AIRBORNE` — pemain di udara di luar trik (mis. drop/ramp).
- `TRICK` — rotasi papan/rider berjalan selama `duration`.
- `FALL` — papan lepas, rider jatuh, gerak dibekukan.
- `RECOVERY` — rider dan papan dikembalikan ke transform aman.

Proteksi input:

- Cooldown `trick_cooldown` (default 0,35 s) mencegah spam.
- Permintaan ditolak saat trik masih berjalan (`trick_in_progress`).
- Permintaan ditolak saat fall/recovery (`recovering`).
- Permintaan ditolak saat tidak menyentuh tanah (`not_grounded`).
- `last_reject_reason` dan sinyal `state_changed` tersedia untuk debugging.

Hook fisika yang dipakai:

| Fungsi | Efek |
|---|---|
| `launch(vertical_speed, forward_boost)` | Menambah kecepatan vertikal dan dorongan kecil, lalu memberi launch grace dua frame |
| `freeze_movement(true)` | Menahan pemain selama fall/recovery |
| `restore_visual_basis()` | Menyelaraskan visual dengan heading setelah recovery |

## 5. Input gesture Android

`TrickGesturePad` adalah area `Control` yang mendeteksi flick satu sentuhan.
Arah menentukan trik:

| Arah flick | Trik |
|---|---|
| Atas | Ollie |
| Bawah / bawah-kiri / bawah-kanan | Pop Shove-it |
| Kiri | Kickflip |
| Kanan | Heelflip |
| Kiri-atas | Frontside 180 |
| Kanan-atas | Backside 180 |

Ketentuan anti-input-ganda:

- Jarak minimum `minimum_swipe` (default 58 px).
- Durasi maksimum `maximum_duration` (default 0,55 s).
- Kecepatan minimum `minimum_speed` (default 150 px/s).
- Cooldown `input_cooldown` (default 0,28 s).
- Satu gesture hanya memicu satu trik.
- Sentuhan di luar area pad diabaikan.

Kontrol keyboard untuk editor:

| Tombol | Trik |
|---|---|
| `1` | Ollie |
| `2` | Kickflip |
| `3` | Heelflip |
| `4` | Pop Shove-it |
| `5` | Frontside 180 |
| `6` | Backside 180 |

## 6. Evaluasi pendaratan

`LandingEvaluator` menilai pendaratan dari lima besaran:

- residual yaw, roll, dan pitch papan terhadap target trik,
- kecepatan impact vertikal,
- kecepatan horizontal saat menyentuh tanah,
- alignment kaki terhadap deck,
- apakah trik sudah selesai.

Hasilnya salah satu dari:

| Kualitas | Efek |
|---|---|
| `CLEAN` | Skor penuh, sedikit menambah balance |
| `IMPERFECT` | Skor 55%, kecepatan tersisa 62%, balance −30% |
| `FAILED` | Skor 0, memicu fall/ragdoll |

Toleransi utama ada di `TrickDefinition`:

| Parameter | Arti |
|---|---|
| `clean_yaw/roll/pitch_tolerance` | Batas sudut untuk pendaratan bersih |
| `imperfect_yaw/roll/pitch_tolerance` | Batas sudut sebelum dianggap gagal |
| `clean_impact_limit` / `fail_impact_limit` | Batas impact vertikal |
| `clean_speed_limit` / `fail_speed_limit` | Batas kecepatan horizontal |
| `clean_feet_threshold` / `fail_feet_threshold` | Ambang alignment kaki |

`measure_foot_alignment()` memproyeksikan posisi sepatu ke ruang lokal papan,
lalu menilai jarak lateral, memanjang, dan tinggi terhadap deck. Tidak ada
shape query tambahan, sehingga murah untuk Android.

## 7. Collision

Collision memakai collider sederhana yang sudah ada:

- Papan/pemain: capsule memanjang dari Tahap 2.
- Tanah, ramp, obstacle, dan dinding: `BoxShape3D`.

Sistem trik menambahkan satu pemeriksaan:

- `_check_environment_collisions()` membaca `get_slide_collision()` setelah
  `move_and_slide()`.
- Hanya collision dengan komponen normal mendatar dan kecepatan cukup tinggi
  yang dihitung sebagai tabrakan.
- `report_environment_impact()` memicu fall saat impact melewati
  `collision_fall_speed` (default 6,5 m/s).
- `collision_cooldown` mencegah fall berulang dari kontak yang sama.

Karena fisika tetap milik `CharacterBody3D`, tidak ada penetrasi, tidak ada
dorongan tak terduga, dan pemain tidak terkunci. Papan yang terlepas saat
ragdoll memakai integrasi balistik sederhana dengan pantulan ringan di tanah.

## 8. Ragdoll dan recovery

`FallRagdoll` adalah ragdoll prosedural, bukan simulasi rigid body penuh:

- Saat fall, animator rider dimatikan sementara.
- Joint rig digerakkan dengan spring teredam menuju pose jatuh.
- Root rider dimiringkan mengikuti arah dan kekuatan momentum.
- Papan dilepas dari `Visual`, dipindahkan ke parent scene, lalu bergerak
  balistik dan memantul ringan di tanah.
- Setelah `fall_duration` (default 1,25 s), sinyal `finished` memulai recovery.
- Recovery mengembalikan rider dan papan dengan interpolasi halus
  (`recovery_duration`, default 0,45 s), lalu animator diaktifkan kembali.

Fall dipicu oleh:

- pendaratan `FAILED`,
- balance habis setelah pendaratan imperfect berulang,
- tabrakan lingkungan berkecepatan tinggi,
- pendaratan keras di luar trik (`hard_landing_limit`).

Recovery memilih transform aman lewat `_find_safe_transform()`:

- mencoba transform aman terakhir, posisi saat ini, lalu cincin kandidat,
- raycast ke bawah untuk menemukan permukaan dengan normal mendatar,
- sphere query untuk memastikan tidak ada objek di ruang spawn,
- pemain ditempatkan sedikit di atas permukaan agar tidak tembus objek,
- kecepatan dan steer di-reset, lalu kontrol dikembalikan.

## 9. Skor dan feedback

`TrickScoreSystem` hanya bergantung pada `TrickDefinition` dan hasil
`LandingEvaluator`, sehingga mudah diperluas:

- Skor dasar per trik.
- Combo bertambah untuk pendaratan bersih beruntun.
- `register_rule(callable)` menambah aturan skor baru tanpa mengubah controller.
- Event berisi `trick_id`, `display_name`, `quality`, `base_score`,
  `multiplier`, `combo`, `points`, dan `total`.

`TrickFeedbackUI` menampilkan:

- nama trik saat dimulai,
- kualitas pendaratan (`CLEAN` / `IMPERFECT` / `FAILED`),
- poin yang didapat,
- pesan `BAILED` beserta alasan saat fall,
- pesan `RECOVERED` setelah pulih.

Tidak ada aturan skor di UI; Stage 5+ dapat mengganti sistem skor tanpa
mengubah tampilan.

## 10. Scene pengujian Stage 4

Buka:

```bash
godot --path . res://scenes/tests/stage4_gameplay_test.tscn
```

Isi scene:

- **FlatStart** — runway lebar untuk push dan mencoba trik.
- **SmallRamp** — tanjakan landai untuk latihan airborne.
- **JumpRamp** — tanjakan lebih tinggi untuk lompatan.
- **LandingArea** — area datar panjang untuk mendarat.
- **Obstacle** — kotak rendah di sisi runway.
- **CollisionWall** — dinding untuk menguji fall akibat tabrakan.
- **TrickGesturePad** — area flick di bawah tengah layar.
- **TrickFeedback** — overlay nama trik, landing, dan skor.
- **DebugUI** — state trik, airborne, landing, collision, fall, recovery,
  gesture, animasi, skor, posisi, dan FPS.

Kontrol:

| Tombol | Fungsi |
|---|---|
| `1`–`6` | Enam trik inti |
| `W` | Push |
| `S` | Brake |
| `A` / `D` | Steer kiri/kanan |
| `Space` | Prep trik (memperbesar pop) |
| `R` | Reset |

Di perangkat sentuh, gunakan tombol arah/push/brake seperti Stage 3 dan flick
pada pad tengah untuk trik.

## 11. Verifikasi otomatis

```bash
godot --headless --path . --import
godot --headless --path . --script res://tests/smoke_test.gd
godot --headless --path . --script res://tests/stage1_model_test.gd
godot --headless --path . --script res://tests/stage2_physics_test.gd
godot --headless --path . --script res://tests/stage3_systems_test.gd
godot --headless --path . --script res://tests/stage4_systems_test.gd
```

Test Stage 4 mencakup:

- action input `1`–`6` dan key binding,
- katalog enam trik, validasi, dan gerak yang berbeda,
- evaluator landing: bersih, imperfect, sudut gagal, impact gagal, kaki gagal,
- klasifikasi dan pemetaan gesture serta anti-input-ganda,
- integrasi tiap trik: trigger, airborne, selesai, dan mendarat,
- rotasi papan/rider yang sesuai per trik,
- penolakan input ganda,
- landing imperfect dan gagal,
- fall, pelepasan papan, ragdoll, recovery, dan pengembalian kontrol,
- collision lembut vs keras dan fall akibat dinding,
- skor dasar, combo, aturan kustom, kegagalan, dan reset,
- kelengkapan scene uji dan framing kamera.

Test Tahap 0–3 tetap dijalankan sebagai regresi.

## 12. Performa Android

- Ragdoll hanya aktif saat fall; biaya normal gameplay nol.
- Tidak ada rigid body tambahan. Papan memakai integrasi balistik sederhana.
- Collision memakai capsule dan box sederhana.
- Satu raycast dan satu sphere query hanya saat recovery.
- Rotasi trik hanya mengubah `rotation` node visual, tanpa skinning.
- Gesture membaca satu sentuhan pada satu `Control`.
- Tidak ada alokasi node per frame selama gameplay normal.
- Evaluasi landing hanya berjalan sekali per pendaratan.

## 13. Batasan Tahap 4

Belum termasuk:

- Grind dan lip trick.
- Combo trick kompleks atau manual catch.
- Ragdoll rigid body penuh.
- Ragdoll pada obstacle bergerak.
- Challenge system final dan progresi.
- Open-world, multiplayer, kosmetik penuh, atau monetisasi.
- UI final dan menu pengaturan.
- Pengujian performa di perangkat Android fisik.

Batasan ini sengaja ditunda ke tahap berikutnya.
