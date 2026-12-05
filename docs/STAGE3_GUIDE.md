# Tahap 3 — Animasi, Kamera Sinematik, Mantel, dan Kontrol Android

Dokumen ini menjelaskan sistem Tahap 3: animasi rider prosedural, kamera
sinematik dinamis, mantel spring ringan, kontrol touchscreen, dan scene
pengujian terintegrasi.

Status: **Tahap 3 selesai secara fungsional**. Verifikasi otomatis ada di
`tests/stage3_systems_test.gd`. Sensasi kamera, animasi, dan mantel tetap perlu
dicoba manual di scene uji.

Fisika Tahap 2 tidak dibangun ulang. `SkateboardController` tetap menjadi
sumber kebenaran untuk kecepatan, heading, steer, status tanah, push, rem, dan
landing.

## 1. File

| File | Tanggung jawab |
|---|---|
| `scripts/player/rider_animator.gd` | Animasi rider prosedural dari state skateboard |
| `scripts/player/cape_controller.gd` | Spring tiga bone mantel dan LOD jarak kamera |
| `scripts/player/cape_config.gd` | Resource parameter mantel |
| `resources/player/cape_config_default.tres` | Nilai default mantel |
| `scripts/camera/cinematic_camera.gd` | Follow, jarak dinamis, FOV, look-ahead, collision, shake |
| `scenes/camera/cinematic_camera.tscn` | Scene kamera sinematik |
| `scripts/ui/touch_action_button.gd` | Tombol sentuh multi-touch minimalis |
| `scripts/ui/touch_controls.gd` | Layout Simple/Advanced dan safe area |
| `scenes/ui/touch_controls.tscn` | Scene kontrol touchscreen |
| `scripts/ui/stage3_debug_display.gd` | Telemetri gabungan untuk scene uji |
| `scenes/tests/stage3_gameplay_test.tscn` | Track uji Stage 3 |
| `tests/stage3_systems_test.gd` | Test animasi, mantel, kamera, touch, dan scene |

## 2. Integrasi pada player

`scenes/player/skateboard_player.tscn` sekarang berisi:

```text
SkateboardPlayer (CharacterBody3D)
├── CollisionShape3D
├── GroundDetection
└── Visual
    ├── Skateboard
    ├── Rider
    ├── RiderAnimator      # membaca controller, hanya memutar joint
    └── CapeController     # membaca gerak rider, hanya memutar bone mantel
```

Rider berada di `y = 0,008` relatif root player, yaitu permukaan pijak deck.
Root karakter adalah titik kontak kaki. Dengan demikian kaki tetap berada di
deck saat pose netral. Animasi hanya memakai rotasi joint dan bob Hips yang
kecil agar kaki tidak keluar dari papan.

Alur data:

```text
Input keyboard / touch
        ↓
InputMap yang sama
        ↓
SkateboardController (fisika Tahap 2)
        ↓ speed, heading, steer, grounded, landed, prep, brake
        ├── RiderAnimator
        ├── CapeController
        └── CinematicCamera
```

Tidak ada sistem input atau fisika kedua. Touch memakai `Input.action_press()`
dan `Input.action_release()` pada action yang sama dengan keyboard.

## 3. Animasi rider

`RiderAnimator` memakai rig `Node3D` dari Tahap 1 sehingga tidak memerlukan
`Skeleton3D`, impor animasi, atau `AnimationTree`. Pose dihitung setiap physics
frame lalu dihaluskan dengan interpolasi eksponensial.

State yang tersedia:

| State | Pemicu |
|---|---|
| `idle` | Papan hampir diam |
| `cruise` | Meluncur di atas ambang kecepatan |
| `push` | Push aktif atau timer pose push masih berjalan |
| `carve_left` / `carve_right` | Steer melewati ambang pada kecepatan cukup |
| `jump_prep` | Action `skate_prep` ditekan |
| `airborne` | Ground detection menyatakan di udara |
| `landing` | Sinyal landing dengan impact cukup |
| `braking` | Rem aktif saat masih bergerak |

Prioritas state: airborne, landing, jump preparation, braking, push, carve,
cruise, lalu idle. Steering dan lean tubuh tetap diterapkan sebagai lapisan
tambahan sehingga push sambil menikung tetap terlihat wajar.

`skate_prep` **tidak menambah lompatan**. Action ini hanya memicu crouch dan
zoom kamera. Airborne/landing berasal dari drop, ramp, atau permukaan yang sudah
ada. Mekanik ollie/trik tetap ditunda ke tahap berikutnya.

Parameter penting di `rider_animator.gd`:

| Parameter | Arti |
|---|---|
| `pose_response` | Kecepatan transisi antar-pose |
| `push_pose_duration` | Lama pose dorongan terlihat |
| `landing_pose_duration` | Lama pose kompresi mendarat |

Expose untuk debugging/test: `get_state_name()`, `get_current_rotation()`,
`get_rest_rotation()`, `get_debug_state()`, dan sinyal `state_changed`.

## 4. Kamera sinematik dinamis

`CinematicCamera` adalah `Camera3D` dengan perilaku:

- Follow halus dari belakang dengan offset samping tipis.
- Jarak dasar lebar dan bertambah saat kecepatan naik.
- Yaw kamera mengikuti heading secara bertahap, tidak langsung berputar.
- Look-ahead ke arah gerak, dengan peredaman agar tidak goyang.
- FOV melebar halus dari 68° ke 76° saat kecepatan tinggi.
- Satu raycast dari pivot ke posisi kamera untuk collision.
- Shake mendarat sangat ringan dan cepat mereda.
- Prep trik memperpendek jarak dan mengecilkan FOV sedikit.
- Airborne menambah jarak/tinggi kamera tipis agar papan tetap terlihat.

Tidak memakai `SpringArm3D`; collision dibuat eksplisit agar mudah diuji dan
di-tune. Raycast berjalan satu kali per physics frame dan mengabaikan collider
player.

Parameter penting:

| Parameter | Default | Arti |
|---|---:|---|
| `base_distance` | 7,2 m | Jarak kamera saat pelan |
| `max_distance` | 9,8 m | Jarak saat kecepatan tinggi |
| `base_height` | 2,75 m | Tinggi kamera dari root player |
| `look_height` | 1,02 m | Titik fokus pada tubuh rider |
| `side_offset` | 0,32 m | Offset sinematik ke samping |
| `look_ahead` | 1,1 m | Look-ahead maksimum |
| `follow_speed` | 7,0 | Kehalusan follow posisi |
| `turn_follow_speed` | 2,4 | Kehalusan mengikuti belokan |
| `distance_response` | 1,7 | Kehalusan perubahan jarak |
| `base_fov` / `high_speed_fov` | 68° / 76° | Rentang FOV |
| `collision_margin` | 0,32 m | Jarak aman kamera dari dinding |
| `landing_shake_strength` | 0,055 m | Amplitudo shake maksimum |
| `trick_prep_distance` | 0,85 m | Zoom saat prep trik |

Hook untuk sistem trik mendatang:

```gdscript
camera.set_trick_prep_active(true)
camera.set_trick_prep_active(false)
```

Telemetri kamera tersedia lewat `get_telemetry()`, termasuk jarak target,
jarak aktual, FOV, status obstructed, rasio collision, look-ahead focus, dan
status shake.

## 5. Mantel ringan

`CapeController` memakai tiga bone yang sudah ada:

```text
Chest/Mantle/MantleRoot → MantleMid → MantleEnd
```

Setiap bone memiliki sudut dan angular velocity sendiri. Target sudut dibentuk
dari:

- kecepatan lokal karakter,
- akselerasi/perlambatan,
- laju belokan,
- angin dengan gust ringan,
- status airborne,
- impulse saat mendarat.

Bagian atas (`MantleRoot`) hanya menerima sebagian kecil gerakan, bagian tengah
mengikuti tubuh, dan ujung bergerak paling bebas. Total respons dibagi agar
ujung mantel tidak melewati batas sudut maksimum.

Tidak ada simulasi cloth, collision kain, atau plugin tambahan. LOD mengurangi
simulasi saat kamera jauh; di luar `lod_end_distance` bone kembali ke rest dan
simulasi berhenti.

Semua parameter ada di `resources/player/cape_config_default.tres`:

| Parameter | Default | Arti |
|---|---:|---|
| `stiffness` | 24,0 | Kekakuan spring |
| `damping` | 5,2 | Peredaman osilasi |
| `movement_response` | 0,032 | Respons terhadap kecepatan lokal |
| `acceleration_response` | 0,0045 | Respons terhadap akselerasi |
| `max_movement_angle_degrees` | 32° | Batas total gerakan mantel |
| `wind_influence` | 0,2 | Pengaruh angin |
| `wind_direction` | (0,65; 0; 0,35) | Arah angin dunia |
| `wind_gust_amount` | 0,35 | Variasi hembusan |
| `air_response` | 0,16 | Gerakan tambahan di udara |
| `landing_impulse` | 0,08 | Sentakan saat mendarat |
| `root_response` | 0,20 | Porsi gerak bagian atas |
| `mid_response` | 0,35 | Porsi gerak bagian tengah |
| `end_response` | 0,45 | Porsi gerak ujung |
| `lod_start_distance` | 22 m | Awal pengurangan simulasi |
| `lod_end_distance` | 38 m | Simulasi berhenti |

Panduan tuning singkat:

- Mantel terlalu kaku: kecilkan `stiffness`.
- Mantel terlalu bergetar: naikkan `damping`.
- Mantel terlalu liar saat cepat: kecilkan `movement_response` atau
  `max_movement_angle_degrees`.
- Mantel terlalu banyak bergerak saat diam: kecilkan `wind_influence`.
- Ujung terlihat seperti sayap: kecilkan `end_response`, atau turunkan
  `air_response`/`landing_impulse`.

## 6. Kontrol touchscreen

Scene `scenes/ui/touch_controls.tscn` membuat UI secara programatik agar ukuran
dan posisi mengikuti viewport serta safe area perangkat.

### Simple mode

- Kiri: tombol belok kiri dan kanan.
- Kanan: push dan brake.

### Advanced mode

- Sama dengan Simple.
- Ditambah tombol `PREP` di atas cluster kanan untuk persiapan trik.
- Belum ada implementasi trik kompleks.

Chip kecil di kanan atas (`ADV`/`SIM`) mengganti mode. Advanced menjadi default
di scene uji.

Ketentuan yang diterapkan:

- Tombol berbentuk lingkaran dengan ukuran minimum yang nyaman disentuh.
- Posisi di sudut bawah, tidak menutupi karakter/papan di tengah layar.
- Root UI memakai `MOUSE_FILTER_IGNORE`; tombol hanya memproses area sentuhnya.
- Multi-touch didukung: setiap tombol menyimpan indeks sentuh sendiri.
- Dua tombol dapat aktif bersamaan, misalnya steer + push.
- Action dilepas saat sentuhan berakhir, tombol disembunyikan, atau tree keluar.
- Layout memakai safe area `DisplayServer` yang dipetakan ke ukuran viewport.
- Keyboard tetap aktif untuk pengujian editor.

Mapping action:

| Tombol | Action |
|---|---|
| Belok kiri | `skate_left` |
| Belok kanan | `skate_right` |
| Push | `skate_push` |
| Brake | `skate_brake` |
| Prep | `skate_prep` |
| Reset (keyboard) | `skate_reset` |

## 7. Scene pengujian Stage 3

Buka:

```bash
godot --path . res://scenes/tests/stage3_gameplay_test.tscn
```

Isi scene:

- **FlatStart** — runway lebar untuk push, coast, rem, dan carving.
- **Ramp** — tanjakan landai menuju plateau.
- **Plateau** — area datar setinggi sekitar 1,2 m.
- **DropLanding** — penurunan mendadak untuk memicu airborne dan landing.
- **Obstacle** — kotak rendah di sisi kanan runway.
- **Pohon dekoratif** — memberi parallax untuk kamera lebar.
- **CinematicCamera** — kamera final Stage 3.
- **TouchControls** — UI Simple/Advanced.
- **DebugUI** — state animasi, kecepatan, status tanah, kamera, mode touch,
  posisi, dan FPS.

Kontrol keyboard:

| Tombol | Fungsi |
|---|---|
| `W` | Push |
| `S` | Brake |
| `A` / `D` | Steer kiri/kanan |
| `Space` | Jump preparation / prep trik |
| `R` | Reset |

Untuk menguji airborne/landing, push beberapa kali di runway lalu naik ramp dan
lewati drop. Tidak ada tombol lompat.

## 8. Verifikasi otomatis

```bash
godot --headless --path . --import
godot --headless --path . --script res://tests/smoke_test.gd
godot --headless --path . --script res://tests/stage1_model_test.gd
godot --headless --path . --script res://tests/stage2_physics_test.gd
godot --headless --path . --script res://tests/stage3_systems_test.gd
```

Test Stage 3 mencakup:

- action input baru dan key binding,
- struktur player, animator, mantel, dan resource config,
- kaki rider berada di deck,
- state idle, push, cruise, braking, carve kiri/kanan, prep, airborne, landing,
- respons mantel, batas sudut, dan LOD jarak kamera,
- kamera aktif, framing, jarak dinamis, FOV, look-ahead, prep zoom,
  collision, dan landing shake,
- layout touch, safe boundary, Simple/Advanced, serta input simultan,
- scene Stage 3 lengkap dan lintasan yang benar-benar menghasilkan
  airborne/landing.

Test Tahap 1 dan Tahap 2 tetap dijalankan sebagai regresi.

## 9. Performa Android

- Animasi hanya memutar joint `Node3D`; tidak ada skinning atau animation tree.
- Mantel hanya tiga bone dan beberapa operasi float per frame.
- Spring mantel berhenti saat kamera jauh.
- Kamera memakai satu raycast per physics frame.
- Tidak ada alokasi node per frame selama gameplay.
- Efek kamera dibatasi: FOV 68–76°, shake maksimum sekitar 5,5 cm, tanpa
  motion blur atau post-process tambahan.
- Touch UI hanya memiliki lima tombol action dan satu chip mode.

## 10. Batasan Tahap 3

Belum termasuk:

- Ollie, kickflip, grind, atau sistem trik.
- Ragdoll dan bail.
- Animasi impor `Skeleton3D`/`AnimationTree`.
- Cloth physics, collision kain, atau simulasi mantel berlapis.
- Kamera orbit manual, photo mode, atau shake berbasis kamera sinematik.
- Gamepad mapping final.
- UI final, menu pengaturan, dan penyimpanan preferensi mode kontrol.
- Pengujian performa di perangkat Android fisik.

Semua batasan ini sengaja ditunda ke tahap berikutnya.
