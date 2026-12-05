# Project Skate — Project Plan

Dokumen ini adalah acuan visi, ruang lingkup, dan urutan pengembangan Project
Skate. Project dibangun dari nol; tidak memakai kode atau aset dari prototype
repository lain. Perubahan besar pada arah proyek harus memperbarui dokumen ini.

- **Status:** Tahap 5 — Skatepark pertama, challenge, collectible, dan checkpoint
- **Versi:** `0.6.0`
- **Terakhir diperbarui:** 2026-12-06

## 1. Ringkasan

Project Skate adalah game skateboard 3D bergaya *stylized low-poly* dengan
suasana alam yang tenang, cozy, dan bebas dijelajahi. Pemain berselancar di
jalur menurun, skate spot tersembunyi, dan lanskap alam sambil menikmati
momentum, trik, dan eksplorasi tanpa tekanan berlebihan.

| Aspek | Keputusan |
|---|---|
| Platform utama | Android kelas menengah |
| Engine | Godot 4 |
| Bahasa | GDScript |
| Dimensi | 3D |
| Visual | Stylized low-poly |
| Mode rilis pertama | Offline, single-player |
| Penyimpanan | Local save (`user://`) |
| Orientasi | Landscape |

## 2. Pilar desain

1. **Tenang dan cozy.** Alam, cahaya, dan audio mendukung suasana santai.
   Kegagalan tidak menghukum berat; pemain selalu bisa melanjutkan.
2. **Momentum yang memuaskan.** Fisika skateboard terasa berat, halus, dan
   responsif. Menurun, menikung, dan mendarat terasa nikmat.
3. **Eksplorasi bebas.** Dunia terbuka dengan jalur, rahasia, dan spot yang
   ditemukan lewat rasa ingin tahu, bukan penanda yang membanjiri layar.
4. **Identitas visual kuat.** Low-poly bersih, warna alam, karakter tanpa wajah
   bermantel, dan kamera sinematik yang lebar.
5. **Ramah perangkat menengah.** 30 FPS stabil menjadi batas minimum, tanpa
   dependency internet dan tanpa plugin berlebihan.

## 3. Identitas visual

### Dunia

- Padang rumput dan perbukitan.
- Hutan dan pepohonan.
- Sungai dan danau.
- Pegunungan.
- Jalan menurun dan jalur skateboard.
- Skate spot tersembunyi.
- Jembatan, terowongan, air terjun, dan bangunan kecil.

### Karakter

- Humanoid sederhana, seluruh tubuh hitam polos.
- Tidak memiliki wajah.
- Mengenakan kain mantel atau poncho.
- Mantel dapat dikustomisasi: warna, motif, dan desain.

### Kamera

Konsep **Wide Cinematic Dynamic Camera**:

- Sudut lebih lebar untuk memperlihatkan lingkungan.
- Jarak bertambah saat kecepatan meningkat.
- Mengikuti arah belokan dengan halus.
- Memperlihatkan karakter dan papan saat melompat.
- Sedikit mendekat saat melakukan trik.
- Efek ringan saat mendarat.

## 4. Fitur

### Rilis 1.0 (offline)

| No | Fitur | Keterangan |
|---|---|---|
| 1 | Free Skate | Mode bebas tanpa target. |
| 2 | Spot Challenge | Tantangan di skate spot tertentu. |
| 3 | Exploration | Penjelajahan dunia dan penemuan lokasi. |
| 4 | Trick Challenge | Tantangan rangkaian trik. |
| 5 | Collectibles | Koleksi yang ditemukan saat eksplorasi. |
| 6 | Customization | Karakter, mantel, dan papan. |
| 7 | Local Save | Progres tersimpan di perangkat. |
| 8 | Checkpoint dan Respawn | Titik aman dan pemulihan. |
| 9 | Map dan Photo Mode | Peta navigasi dan mode foto. |
| 10 | Day and Night Cycle | Siklus siang-malam. |
| 11 | Environmental Audio | Ambience alam dan efek lokasi. |
| 12 | Graphics Settings | Preset kualitas untuk Android. |

### Masa depan (bukan bagian rilis pertama)

- Online dan multiplayer.
- Cloud save.
- Konten komunitas.

Versi pertama **tidak boleh** memiliki ketergantungan internet.

## 5. Prinsip teknis

- Struktur modular; satu script satu tanggung jawab utama.
- Hindari script panjang yang mencampur input, fisika, UI, dan audio.
- Gunakan sinyal, grup, dan resource untuk mengurangi coupling.
- Jangan menambah plugin atau dependency tanpa kebutuhan yang jelas.
- Utamakan performa Android: renderer Mobile, kompresi ETC2/ASTC, collider
  sederhana, LOD, jumlah lampu terbatas, dan hindari efek mahal.
- Tidak ada ketergantungan jaringan pada rilis pertama.
- Penamaan file dan folder konsisten (lihat `docs/PROJECT_STRUCTURE.md`).
- Dokumentasikan sistem penting dengan bahasa yang mudah dipahami.
- Jangan membangun sistem yang belum dibutuhkan tahap saat ini.

## 6. Tahapan pengembangan

Setiap tahap harus selesai dan dilaporkan sebelum tahap berikutnya dimulai,
kecuali ada alasan teknis yang jelas dan disetujui.

### Tahap 0 — Foundation

**Tujuan:** Menyiapkan repository, dokumentasi, struktur folder, dan identitas
proyek yang jelas.

**Deliverable:**

- `README.md`, `PROJECT_PLAN.md`, dan dokumentasi struktur.
- `.gitignore` Godot 4 yang sesuai.
- Struktur folder dasar untuk scene, script, aset, audio, UI, dan dokumentasi.
- Konfigurasi Godot awal: nama proyek, renderer Mobile, orientasi landscape,
  physics 60 Hz, kompresi tekstur Android.
- Scene boot minimal di `scenes/core/main.tscn` dan smoke test dasar.

**Exit criteria:** Project dapat diimpor headless tanpa error, smoke test lulus,
dokumentasi lengkap, dan belum ada sistem gameplay.

### Tahap 1 — Model karakter dan skateboard

**Tujuan:** Membuat aset karakter dan papan yang sesuai identitas visual.

**Deliverable:**

- Humanoid low-poly hitam tanpa wajah dengan skeleton dasar.
- Mantel/poncho modular yang bisa diwarnai dan diberi motif.
- Model papan skateboard low-poly yang siap dianimasikan.
- Scene karakter yang bisa diinstansiasi dan LOD dasar.

**Exit criteria:** Karakter dan papan tampil benar, berada dalam anggaran
poligon Android, dan dapat dipakai tahap fisika.

### Tahap 2 — Fisika skateboard

**Tujuan:** Membangun rasa skateboard yang halus dan berbobot.

**Deliverable:**

- Push, brake, carve, momentum, dan pengaruh kemiringan.
- Gravitasi, ground detection, landing, dan stabilitas di ramp.
- Collider papan yang sesuai dan stabil di permukaan miring.
- Parameter fisika terpusat dalam resource.
- Scene uji lintasan dan debug display.

Ollie dan trik dipindahkan ke Tahap 4 agar Tahap 2 fokus pada gerak dasar.

**Exit criteria:** Loop bermain dasar stabil, tidak jitter, dan test fisika lulus.

### Tahap 3 — Animasi, kamera, mantel, dan kontrol Android

**Tujuan:** Menyatukan karakter, kamera sinematik, dan kontrol sentuh.

**Deliverable:**

- Animasi dasar prosedural: idle, cruise, push, carve kiri/kanan,
  jump preparation, airborne, landing, dan braking.
- Simulasi mantel spring tiga bone tanpa plugin cloth berat, lengkap dengan
  parameter dan LOD jarak kamera.
- Wide Cinematic Dynamic Camera: follow halus, jarak dinamis, look-ahead,
  collision, FOV halus, dan landing shake ringan.
- Kontrol sentuh Simple/Advanced yang memakai InputMap yang sama dengan
  keyboard. Gamepad ditunda sampai kebutuhan rilis jelas.
- Scene pengujian terintegrasi dengan runway, ramp, plateau, drop, obstacle,
  kamera, touch UI, dan debug display.

**Exit criteria:** Sistem terintegrasi dan lolos test otomatis. Validasi sensasi
kontrol dan performa di perangkat Android fisik dilakukan sebelum rilis.
Ollie, trik, dan bail tetap berada di Tahap 4.

### Tahap 4 — Trik, collision, dan ragdoll sederhana

**Tujuan:** Menambah kedalaman bermain dan kegagalan yang tidak menghukum.

**Deliverable:**

- Daftar trik inti, combo, dan skor.
- Collision yang andal untuk grind, lip, dan obstacle.
- Ragdoll sederhana serta recovery ke checkpoint.

**Exit criteria:** Tidak ada state macet, ragdoll pulih dengan benar, dan trik
tercatat konsisten.

### Tahap 5 — Skatepark pertama dan challenge

**Tujuan:** Membuat area bermain terarah pertama.

**Deliverable:**

- Satu skatepark lengkap dengan alur dan landmark.
- Spot Challenge dan Trick Challenge dasar.
- Collectible awal serta checkpoint.

**Exit criteria:** Sesi bermain 15–20 menit yang utuh dan dapat diulang.

### Tahap 6 — Lingkungan open-world dan world streaming

**Tujuan:** Memperluas dunia dan menjaga memori tetap terkendali.

**Deliverable:**

- Pembagian region, streaming/chunk, dan LOD.
- Jalan menurun, jalur skate, jembatan, terowongan, air terjun, dan spot rahasia.
- Transisi antar area yang mulus sesuai batas perangkat.

**Exit criteria:** Perjalanan antar region berjalan tanpa lonjakan memori atau
frame drop berat di perangkat target.

### Tahap 7 — Atmosfer, audio, dan day-night cycle

**Tujuan:** Membangun suasana tenang dan hidup.

**Deliverable:**

- Siklus siang-malam dan pencahayaan yang hemat performa.
- Ambience alam, musik, dan SFX lingkungan.
- Mixer audio dan pengaturan volume.

**Exit criteria:** Perubahan waktu berjalan mulus, audio stabil, dan tidak ada
dependency online.

### Tahap 8 — Progression, save, checkpoint, dan collectible

**Tujuan:** Memberi rasa kemajuan yang tersimpan.

**Deliverable:**

- Progres pemain, unlock, dan statistik.
- Local save tahan korupsi di `user://`.
- Checkpoint, respawn, collectible, dan peta.

**Exit criteria:** Save bertahan setelah restart, aman dari data rusak, dan tidak
memerlukan cloud.

### Tahap 9 — Customization dan kosmetik

**Tujuan:** Membuat karakter dan papan terasa milik pemain.

**Deliverable:**

- Kustomisasi warna, motif, dan desain mantel.
- Kustomisasi papan.
- UI preview dan unlock kosmetik.

**Exit criteria:** Perubahan terlihat langsung, tersimpan, dan performa tetap
stabil.

### Tahap 10 — Optimasi dan graphics settings

**Tujuan:** Memastikan pengalaman stabil di Android kelas menengah.

**Deliverable:**

- Profiling CPU/GPU, pengurangan draw call, LOD, dan tekstur terkompresi.
- Preset grafis Low/Medium/High.
- Uji termal dan durasi bermain panjang.

**Exit criteria:** 30 FPS stabil di perangkat target, tanpa crash atau memory
leak yang terdeteksi.

### Tahap 11 — Testing dan persiapan rilis

**Tujuan:** Menyiapkan build rilis yang layak.

**Deliverable:**

- Test otomatis, uji perangkat, dan perbaikan bug.
- Build APK/AAB bertanda tangan.
- Checklist rilis, kredit, privasi, dan materi store.

**Exit criteria:** Build rilis terpasang dan dimainkan tanpa masalah kritis.

### Tahap 12 — Pengembangan fitur online (masa depan)

**Tujuan:** Menambahkan fitur online setelah rilis pertama stabil.

**Deliverable:** Akun, multiplayer, cloud save, dan layanan pendukung.

**Exit criteria:** Ditentukan setelah evaluasi rilis 1.0. Tahap ini tidak boleh
memengaruhi mode offline.

## 7. Status saat ini

| Area | Status |
|---|---|
| Repository dan dokumentasi | Selesai (Tahap 0) |
| Konfigurasi Godot dasar | Selesai (Tahap 0) |
| Scene boot minimal | Selesai (Tahap 0) |
| Karakter dan papan | Selesai (Tahap 1) |
| Fisika skateboard | Selesai (Tahap 2) |
| Animasi karakter | Selesai (Tahap 3) |
| Kamera sinematik | Selesai (Tahap 3) |
| Mantel dinamis | Selesai (Tahap 3) |
| Kontrol touchscreen | Selesai (Tahap 3) |
| Trik inti dan skor | Selesai (Tahap 4) |
| Collision dan obstacle | Selesai (Tahap 4) |
| Ragdoll dan recovery | Selesai (Tahap 4) |
| Feedback trik | Selesai (Tahap 4) |
| Skatepark pertama | Selesai (Tahap 5) |
| Spot dan Trick Challenge | Selesai (Tahap 5) |
| Collectible dan checkpoint | Selesai (Tahap 5) |
| Dunia open-world dan streaming | Belum |
| Audio dan atmosfer | Belum |
| Save dan progression | Belum |
| Build Android | Tooling selesai; build Stage 5 belum diuji di perangkat |

## 8. Risiko dan keputusan terbuka

| Risiko | Dampak | Rencana |
|---|---|---|
| Anggaran performa Android | Frame drop dan panas | Target 30 FPS, LOD, collider sederhana, batasi lampu dan efek. |
| Simulasi mantel | Bisa mahal di perangkat menengah | Gunakan bone/spring sederhana, bukan plugin cloth berat. |
| Lisensi kode proyek belum ada | Status distribusi belum jelas | Putuskan sebelum rilis publik. |
| Dunia terbuka besar | Memori dan waktu muat | Streaming region dan LOD sejak Tahap 6. |

## 9. Aturan kerja

- Audit sebelum mengubah.
- Jelaskan rencana dan dapatkan persetujuan untuk perubahan besar.
- Jangan menghapus atau menimpa aset tanpa persetujuan.
- Jangan push ke GitHub tanpa persetujuan.
- Jangan mengklaim berhasil tanpa pengujian.
- Jangan melompati tahap tanpa alasan yang jelas.
