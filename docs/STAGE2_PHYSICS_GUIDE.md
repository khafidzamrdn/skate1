# Tahap 2 — Panduan Fisika Skateboard

Dokumen ini menjelaskan sistem fisika skateboard Tahap 2: model gerak, modul,
parameter, deteksi tanah, perilaku lereng, scene pengujian, dan batasannya.

Status: **Tahap 2 selesai secara fungsional**. Verifikasi otomatis tersedia di
`tests/stage2_physics_test.gd`. Sensasi berkendara tetap perlu dicoba manual di
scene uji.

## 1. Model gerak

Sistem memakai `CharacterBody3D` dengan model **scalar speed + heading**, bukan
simulasi empat roda:

- `speed` (m/s) menyimpan momentum. Nilainya tidak pernah negatif.
- `heading` adalah vektor satuan yang selalu menyinggung permukaan.
- Kecepatan akhir adalah `heading * speed`.
- Steering memutar `heading` mengelilingi normal permukaan.
- Komponen gravitasi yang sejajar lereng menambah atau mengurangi `speed`.

Alasan pemilihan model ini:

- Stabil di lereng dan sambungan permukaan; tidak ada getaran roda.
- Ringan untuk Android: tidak ada raycast per roda atau simulasi suspensi.
- Perilaku mudah diprediksi dan di-tune.
- Cukup untuk target Stage 2: bergerak, push, rem, carving, tanjakan, turunan.

Keterbatasan yang disadari: belum ada lateral slip/drift, belum ada putaran
roda visual, dan papan tidak bisa bergerak mundur.

## 2. File

| File | Tanggung jawab |
|---|---|
| `scripts/player/skateboard_config.gd` | Resource parameter fisika |
| `resources/skateboard/skateboard_config_default.tres` | Nilai default parameter |
| `scripts/player/skateboard_physics.gd` | Perhitungan murni (friksi, rem, steering, lereng) |
| `scripts/player/ground_detection.gd` | Grounded/air/landing, normal, friksi permukaan |
| `scripts/player/skateboard_controller.gd` | Input, state, `move_and_slide`, visual tilt/lean |
| `scenes/player/skateboard_player.tscn` | Player lengkap dengan collider dan visual |
| `scenes/tests/skateboard_physics_test.tscn` | Lintasan uji dan debug display |
| `scripts/ui/skateboard_debug_display.gd` | Label debug kecepatan/status/slope |
| `scripts/camera/debug_chase_camera.gd` | Kamera uji mengikuti pemain |
| `tests/stage2_physics_test.gd` | Unit test, input test, dan integrasi fisika |

## 3. Struktur player

```text
SkateboardPlayer (CharacterBody3D, collision_layer 2, mask 1)
├── CollisionShape3D      # CapsuleShape3D radius 0.06, height 0.72, diputar ke sumbu Z
├── GroundDetection       # Node pemantau tanah
└── Visual
    ├── Skateboard        # scene papan dari Tahap 1
    └── Rider             # karakter dari Tahap 1, stance menyamping
```

Root berada di tengah deck. Bagian bawah capsule berada di `y = -0,082`, sama
dengan kontak roda papan. Artinya, jika permukaan tanah di `y = 0`, root pemain
berada di `y = 0,082` dan roda tepat menyentuh tanah.

Collider berupa satu capsule memanjang di sumbu Z. Tidak ada collider per roda.

## 4. Urutan simulasi per physics frame

`SkateboardController._physics_process()`:

1. Baca input (atau kontrol test saat `input_enabled = false`).
2. Kurangi cooldown push.
3. Jika sedang di tanah, jalankan `_step_grounded()`:
   - proyeksikan `heading` ke bidang permukaan,
   - perbarui steering dan putar `heading`,
   - terapkan rem atau push + friksi,
   - tambahkan akselerasi lereng,
   - batasi `speed` dan set `velocity = heading * speed`.
4. Jika di udara, jalankan `_step_airborne()`:
   - tambahkan gravitasi,
   - izinkan steering udara terbatas,
   - perbarui `heading` dan `speed` dari velocity.
5. Putar root mengikuti arah horizontal `heading`.
6. `move_and_slide()`.
7. `GroundDetection.update_from_body()` memperbarui state, memicu landing,
   dan membaca friksi permukaan.
8. Ratakan visual ke normal tanah dan beri lean sesuai steering.

`SkateboardPhysics` tidak mengakses node, sehingga seluruh perhitungan dapat
diuji tanpa scene.

## 5. Parameter

Semua nilai ada di `resources/skateboard/skateboard_config_default.tres` dan
dapat diubah tanpa menyentuh kode.

| Parameter | Default | Arti |
|---|---:|---|
| `max_push_speed` | 10 m/s | Batas kecepatan hasil push |
| `max_roll_speed` | 18 m/s | Batas kecepatan saat turunan |
| `coast_friction` | 0,35 m/s² | Perlambatan saat tidak memberi input |
| `air_drag` | 0,002 | Drag kuadratik tambahan |
| `stop_threshold` | 0,05 m/s | Ambang berhenti |
| `push_speed` | 2 m/s | Tambahan target per push |
| `push_acceleration` | 16 m/s² | Kecepatan respons push |
| `push_duration` | 0,25 s | Lama satu push |
| `push_cooldown` | 0,55 s | Jeda antar-push |
| `brake_deceleration` | 7 m/s² | Perlambatan rem |
| `steer_rate_low_speed` | 2,2 rad/s | Laju belok saat pelan |
| `steer_rate_high_speed` | 0,9 rad/s | Laju belok saat cepat |
| `steer_response` | 10 | Kehalusan input steering |
| `carve_drag` | 0,8 m/s² | Pengurangan kecepatan saat carving |
| `max_lean_angle_degrees` | 18° | Kemiringan visual maksimum |
| `gravity` | 9,8 m/s² | Gravitasi |
| `slope_gravity_scale` | 1,0 | Pengali pengaruh lereng |
| `floor_snap_length` | 0,2 m | Jarak tempel ke lantai |
| `floor_max_angle_degrees` | 50° | Sudut lantai maksimum |
| `surface_friction_default` | 1,0 | Friksi default |
| `air_steer_factor` | 0,15 | Pengali steering di udara |
| `landing_speed_retention` | 0,97 | Kecepatan horizontal yang dipertahankan saat mendarat |
| `align_speed` | 8 | Kecepatan visual mengikuti normal |
| `lean_response` | 6 | Kecepatan visual masuk/keluar lean |

### Panduan tuning

- Push terasa terlalu kuat: kecilkan `push_speed` atau `push_acceleration`.
- Push terlalu sering: naikkan `push_cooldown`.
- Papan terlalu cepat berhenti: kecilkan `coast_friction`.
- Belokan terlalu tajam: kecilkan `steer_rate_low_speed`.
- Belokan terlalu loyo di kecepatan tinggi: naikkan `steer_rate_high_speed`.
- Lereng terasa terlalu berat: kecilkan `slope_gravity_scale`.
- Papan terasa melayang di undakan kecil: naikkan `floor_snap_length`.
- Visual terlalu goyang: kecilkan `align_speed` atau `lean_response`.

## 6. Push

Push bekerja sebagai impulse bertahap, bukan tambahan kecepatan instan:

- Saat push dimulai, target = `min(speed + push_speed, max_push_speed)`.
- `speed` bergerak menuju target dengan `push_acceleration`.
- Push berhenti setelah `push_duration` atau saat target tercapai.
- Cooldown mencegah push berulang terlalu cepat.
- Push tidak bisa melewati `max_push_speed`; hanya turunan yang bisa
  melewatinya, sampai `max_roll_speed`.

## 7. Rem dan momentum

- Tanpa input, `coast_friction` dan `air_drag` mengurangi kecepatan perlahan.
- Rem memakai `brake_deceleration` dan jauh lebih kuat daripada friksi.
- `stop_threshold` membuat papan benar-benar diam agar tidak bergetar di angka
  mendekati nol.
- Saat mendarat, kecepatan horizontal dipertahankan sebesar
  `landing_speed_retention`.

## 8. Steering dan carving

- Input steering dihaluskan dengan `steer_response`.
- Laju belok interpolasi antara nilai pelan dan cepat berdasarkan
  `speed / max_push_speed`.
- `heading` diputar mengelilingi normal tanah, sehingga di lereng papan tetap
  berbelok mengikuti bidang permukaan.
- Carving mengurangi sedikit kecepatan lewat `carve_drag`.
- Visual papan dan rider dimiringkan hingga `max_lean_angle_degrees` sesuai
  input dan kecepatan. Nilai ini disiapkan untuk animasi Tahap berikutnya.

## 9. Lereng dan gravitasi

`SkateboardPhysics.slope_acceleration()` mengambil komponen gravitasi yang
sejajar permukaan, lalu memproyeksikannya ke `heading`:

- Menanjak: hasil negatif, kecepatan berkurang.
- Menurun: hasil positif, kecepatan bertambah hingga `max_roll_speed`.
- Datar: hasil nol.

Karena `heading` selalu diproyeksikan ke bidang permukaan, papan tidak terdorong
ke dalam tanah. `move_and_slide()` menangani tumbukan dan `floor_snap_length`
menjaga papan tetap menempel saat melewati perubahan kemiringan.

## 10. Ground detection dan stabilitas

`GroundDetection` membaca `is_on_floor()` dan `get_floor_normal()` setelah
`move_and_slide()`. State yang tersedia:

- `is_grounded` — menyentuh tanah.
- `just_landed` / `landed(impact_speed)` — baru mendarat.
- `just_left_ground` / `left_ground` — baru meninggalkan tanah.
- `floor_normal`, `floor_angle_degrees` — orientasi permukaan.
- `air_time` — lama di udara.
- `surface_friction` — dibaca dari metadata `surface_friction` pada collider
  (opsional, default 1,0).

Stabilitas dijaga dengan:

- Satu capsule, bukan empat roda.
- `floor_stop_on_slope = false` agar papan tidak terkunci di lereng.
- `floor_constant_speed = false`.
- Visual mengikuti normal dengan interpolasi eksponensial, bukan langsung.
- `up_direction = Vector3.UP` dan `floor_max_angle = 50°`.

Untuk memberi permukaan berbeda friksi, tambahkan metadata pada `StaticBody3D`:

```gdscript
static_body.set_meta("surface_friction", 0.6)
```

## 11. Scene pengujian

Buka:

```bash
godot --path . res://scenes/tests/skateboard_physics_test.tscn
```

Kontrol keyboard sementara:

| Tombol | Fungsi |
|---|---|
| `W` | Push |
| `S` | Rem |
| `A` / `D` | Belok kiri/kanan |
| `R` | Reset ke titik awal |

Isi lintasan:

- **FlatStart** — jalan datar panjang untuk push, coast, rem, dan steering.
- **Uphill** — tanjakan 2 m sepanjang ±10 m (sekitar 11°).
- **Plateau** — bagian datar di ketinggian 2 m.
- **Downhill** — turunan kembali ke tanah.
- **FlatEnd** — area pendaratan.
- **SideConnector + SideSlope** — permukaan miring ke samping (sekitar 12°).
- **Obstacle** — kotak rendah di sisi kanan lintasan datar.

Debug display menampilkan kecepatan (m/s dan km/j), ground state, sudut lereng,
steering, status push/cooldown, posisi, dan FPS. Kamera uji mengikuti pemain dari
belakang. Keduanya hanya untuk pengujian, bukan sistem final.

## 12. Verifikasi otomatis

```bash
godot --headless --path . --import
godot --headless --path . --script res://tests/stage2_physics_test.gd
```

Test mencakup:

- nilai config dan helper,
- akselerasi bertahap, coast, rem, steering, proyeksi heading, dan lereng,
- input action `skate_push`, `skate_brake`, `skate_left`, `skate_right`,
  `skate_reset`,
- struktur scene player,
- integrasi di tanah datar: settle, push, cooldown, coast, steering, rem,
  landing,
- integrasi di lereng 8°: settle, deteksi sudut, menanjak, menurun, dan kontak
  tanpa penetrasi,
- struktur scene pengujian dan debug display.

## 13. Performa Android

- Satu `CharacterBody3D` dengan satu capsule; tanpa raycast per roda.
- Perhitungan fisika hanya scalar dan beberapa operasi vektor.
- Tidak ada alokasi node per frame.
- Physics tick tetap 60 Hz dengan `max_physics_steps_per_frame = 8`.
- Visual memakai interpolasi eksponensial yang tidak bergantung frame rate.
- `move_and_slide()` sudah menjadi jalur fisika bawaan Godot yang dioptimalkan.

## 14. Batasan Tahap 2

Tidak termasuk:

- Ollie, kickflip, grind, atau sistem trik.
- Animasi karakter kompleks atau ragdoll.
- Kamera dinamis final.
- UI final atau kontrol touchscreen.
- Multiplayer atau open-world.
- Lateral slip, drift, dan simulasi roda penuh.
- Gerak mundur (switch/fakie).

Semua batasan ini sengaja ditunda ke tahap berikutnya.
