# Tahap 1 — Panduan Model Karakter dan Skateboard

Dokumen ini menjelaskan model primitif Tahap 1, konvensi transform, material,
dan cara memakainya. Model masih berupa placeholder low-poly yang ringan; model
yang lebih detail dapat menggantikannya tanpa mengubah nama node utama.

Status: **Tahap 1 selesai secara struktural**. Verifikasi otomatis tersedia di
`tests/stage1_model_test.gd`. Pemeriksaan tampilan akhir tetap dilakukan dengan
membuka scene uji di Godot Editor.

## 1. File

| File | Isi |
|---|---|
| `scenes/characters/player_character.tscn` | Karakter, rig, dan mantel |
| `scenes/skateboard/skateboard.tscn` | Deck, grip, nose, tail, truck, roda |
| `scenes/tests/character_board_test.tscn` | Karakter berdiri di atas papan |
| `scripts/player/character_rig.gd` | Daftar joint dan akses mantel |
| `scripts/skateboard/skateboard_rig.gd` | Akses komponen dan offset papan |
| `assets/characters/materials/` | Material tubuh dan mantel |
| `assets/skateboard/materials/` | Material deck, grip, truck, roda |
| `tests/stage1_model_test.gd` | Test struktur, material, dan geometri |

## 2. Konvensi transform

### Karakter

- Root `PlayerCharacter` berada di **titik kontak kaki** (`y = 0`).
- Karakter menghadap **-Z**.
- Tinggi total sekitar **1,66 m**.
- Rig memakai joint `Node3D`, bukan `Skeleton3D` skinned. Ini disengaja agar
  scene primitif bisa dibuka tanpa pipeline impor. Nama joint dipertahankan
  supaya bisa diganti model GLB/Skeleton3D di tahap berikutnya.
- Mantel adalah subtree terpisah (`Chest/Mantle`) dengan rantai bone sendiri:
  `MantleRoot → MantleMid → MantleEnd`.

### Papan

- Root `Skateboard` berada di **tengah deck**.
- Nose menghadap **-Z**, tail menghadap **+Z**.
- Panjang total sekitar **0,84 m**, lebar **0,23 m**.
- Kontak roda berada di `y = -0,082 m` terhadap root.
- Permukaan pijak (grip tape) berada di `y = 0,008 m`.
- Offset karakter dari root papan: **0,090 m**.

Nilai offset dihitung oleh `SkateboardRig` dari AABB mesh, jadi tetap benar bila
ukuran primitif disesuaikan:

```gdscript
var ground_offset := board.get_ground_offset()          # 0.082
var mount_offset := board.get_character_mount_offset()  # 0.090
```

## 3. Struktur karakter

```text
PlayerCharacter
└── Rig (CharacterRig)
    ├── Hips
    │   ├── Spine
    │   │   └── Chest
    │   │       ├── Neck → Head
    │   │       ├── Shoulder.L/R → UpperArm → LowerArm → Hand
    │   │       └── Mantle
    │   │           └── MantleRoot → MantleMid → MantleEnd
    │   ├── Thigh.L → Shin.L → Foot.L
    │   └── Thigh.R → Shin.R → Foot.R
    └── mesh tubuh menempel pada joint masing-masing
```

Joint yang tersedia: `Hips`, `Spine`, `Chest`, `Neck`, `Head`, `Shoulder.L/R`,
`UpperArm.L/R`, `LowerArm.L/R`, `Hand.L/R`, `Thigh.L/R`, `Shin.L/R`,
`Foot.L/R`.

Mantel terdiri dari tiga mesh terpisah:

- `MantleUpperMesh` — poncho atas.
- `MantleLowerMesh` — poncho bawah.
- `MantleBackFlap` — kain belakang asimetris.

Bagian bawah mantel berada di sekitar `y = 0,54 m`, sehingga kaki, sepatu, dan
papan tetap terlihat.

## 4. Struktur papan

```text
Skateboard
├── Deck
├── GripTape
├── Nose → NoseMesh
├── Tail → TailMesh
├── TruckFront
│   ├── Baseplate
│   ├── Hanger
│   ├── Axle
│   ├── WheelFL
│   └── WheelFR
└── TruckBack
    ├── Baseplate
    ├── Hanger
    ├── Axle
    ├── WheelBL
    └── WheelBR
```

Komponen memakai material terpisah agar mudah dikustomisasi. Nose dan tail
memakai material deck yang sama.

## 5. Material

| Material | Dipakai oleh |
|---|---|
| `M_BodyBlack.tres` | Seluruh mesh tubuh dan sepatu |
| `M_MantleBeige.tres` | Semua mesh mantel |
| `M_DeckWood.tres` | Deck, nose, tail |
| `M_GripTape.tres` | Grip tape |
| `M_TruckMetal.tres` | Baseplate, hanger, axle |
| `M_Wheel.tres` | Empat roda |

Untuk mengubah warna, edit file `.tres` terkait. Jangan mengganti material
langsung di banyak mesh agar tetap mudah dikustomisasi.

## 6. Memakai scene di scene lain

Tambahkan scene ke tree terlebih dahulu, lalu gunakan offset dari rig:

```gdscript
const BOARD_SCENE := preload("res://scenes/skateboard/skateboard.tscn")
const CHARACTER_SCENE := preload("res://scenes/characters/player_character.tscn")

func _place_rider(parent: Node3D, ground_position: Vector3) -> void:
    var board := BOARD_SCENE.instantiate()
    parent.add_child(board)
    board.global_position = ground_position + Vector3.UP * board.get_ground_offset()

    var character := CHARACTER_SCENE.instantiate()
    parent.add_child(character)
    character.global_position = board.global_position \
        + Vector3.UP * board.get_character_mount_offset()
    character.rotation.y = -PI / 2.0 # stance menyamping
```

`character_board_test.tscn` sudah memakai susunan ini. Papan berada di
`y = 0,082` dan karakter di `y = 0,090`.

## 7. Mengganti model primitif

Saat model GLB yang lebih bagus tersedia:

1. Pertahankan nama root `PlayerCharacter` dan `Skateboard`.
2. Pertahankan nama joint utama, atau sesuaikan `JOINT_PATHS` di
   `character_rig.gd`.
3. Pertahankan nama komponen papan, atau sesuaikan `PART_PATHS`,
   `TRUCK_PATHS`, dan `WHEEL_PATHS` di `skateboard_rig.gd`.
4. Ganti `MeshInstance3D` primitif dengan mesh hasil impor.
5. Pastikan origin karakter tetap di kontak kaki dan origin papan tetap di
   tengah deck.

## 8. Verifikasi

```bash
godot --headless --path . --import
godot --headless --path . --script res://tests/smoke_test.gd
godot --headless --path . --script res://tests/stage1_model_test.gd
```

Test Tahap 1 memeriksa antara lain:

- joint rig dan rantai mantel,
- material tubuh hitam dan mantel tan,
- tidak ada node wajah,
- empat roda dan posisi simetris,
- origin/orientasi papan,
- kaki berada di permukaan pijak dan di atas deck,
- kaki tidak menembus truck/roda,
- keseimbangan karakter di tengah papan,
- budget poligon.

Untuk melihat hasil visual:

```bash
godot --path . res://scenes/tests/character_board_test.tscn
```

## 9. Batasan Tahap 1

- Belum ada fisika, gerakan, trik, kontrol, atau kamera dinamis.
- Rig masih transform-based; belum skinned `Skeleton3D`.
- Model masih primitif dan belum memiliki LOD terpisah. Model ini sudah jauh di
  bawah anggaran poligon, sehingga LOD disiapkan saat model diganti GLB.
- Test headless tidak menilai estetika visual.
