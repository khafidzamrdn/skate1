# Build & Rilis Android

Dokumen ini menjelaskan cara membuat APK release dan mengelola keystore agar
update aplikasi tetap bisa dipasang di atas versi lama.

## 1. Aturan keystore (penting)

Android hanya mengizinkan update in-place jika APK baru memakai:

- `package/unique_name` yang sama (`com.projectskate.game`), dan
- **key/certificate penandatangan yang sama**.

Karena itu:

- **Jangan membuat ulang keystore.** Gunakan keystore yang sama selamanya.
- **Jangan mengganti `package/unique_name`** setelah rilis pertama.
- **Naikkan `version/code`** setiap rilis (harus lebih besar dari sebelumnya).
- Simpan keystore + password di tempat aman. Jika hilang, pengguna harus
  uninstall dulu dan data lokal ikut hilang.

Keystore saat ini:

| Item | Nilai |
|---|---|
| File | `~/.local/share/godot/keystores/release.keystore` |
| Alias | `projectskate` |
| SHA-256 certificate | `79:44:A1:5B:9B:E3:B5:AC:6B:FF:FB:DA:F8:89:90:BA:BA:84:70:EA:E5:FD:CC:49:D8:61:08:50:1C:B5:F1:AD` |
| Package | `com.projectskate.game` |

Fingerprint di atas adalah identitas key. `tools/build_android.sh` menolak
build jika keystore yang dipakai menghasilkan fingerprint berbeda.

## 2. Konfigurasi lokal (di luar repo)

Kredensial signing tidak masuk Git. Simpan di:

```text
~/.config/project-skate/keystore.env
```

Isinya:

```bash
GODOT_ANDROID_KEYSTORE_RELEASE_PATH="/path/keystore/release.keystore"
GODOT_ANDROID_KEYSTORE_RELEASE_USER="projectskate"
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="..."
PROJECT_SKATE_KEYSTORE_SHA256="79:44:..."
```

Batasi permission:

```bash
chmod 600 ~/.config/project-skate/keystore.env
```

File ini sudah disiapkan di mesin pengembangan saat ini. Jangan commit file
ini, dan jangan menaruh password di `export_presets.cfg`.

## 3. Membuat APK

```bash
bash tools/build_android.sh
```

Default output: `build/project-skate-<version>.apk`, ditandatangani otomatis
oleh Godot memakai keystore di atas.

> Di Termux jalankan lewat `bash` karena shebang `/usr/bin/env` tidak tersedia.
> Di Linux/macOS, `./tools/build_android.sh` juga bisa dipakai.

Untuk build uji yang langsung membuka scene tertentu:

```bash
BOOT_SCENE=res://scenes/tests/stage4_gameplay_test.tscn \
  bash tools/build_android.sh
```

`BOOT_SCENE` hanya mengubah `run/main_scene` selama proses export, lalu
`project.godot` dikembalikan otomatis.

## 4. Checklist setiap rilis

1. Update versi di `project.godot` (`config/version`, mis. `0.6.0`).
2. Update `export_presets.cfg`:
   - `version/name="0.6.0"`
   - `version/code=6` (selalu naik)
3. Jalankan test:
   ```bash
   godot --headless --path . --script res://tests/smoke_test.gd
   godot --headless --path . --script res://tests/stage1_model_test.gd
   godot --headless --path . --script res://tests/stage2_physics_test.gd
   godot --headless --path . --script res://tests/stage3_systems_test.gd
   ```
4. Build APK dengan `bash tools/build_android.sh`.
5. Commit + push perubahan versi/kode.
6. Buat tag dan GitHub Release, lampirkan APK:
   ```bash
   git tag -a v0.6.0 -m "Project Skate v0.6.0"
   git push origin v0.6.0
   gh release create v0.6.0 build/project-skate-0.6.0.apk \
     --title "Project Skate v0.6.0" --notes-file notes.md
   ```

## 5. Backup keystore

Minimal simpan dua salinan di lokasi berbeda, misalnya:

- password manager / cloud storage pribadi, dan
- arsip terenkripsi di perangkat lain.

Jangan pernah commit `*.keystore`/`*.jks` atau menaruhnya di repositori publik.
`.gitignore` sudah mengecualikan keduanya.

## 6. Opsional: rilis otomatis lewat GitHub Actions

Jika nanti build dipindah ke CI:

- Simpan keystore sebagai secret base64
  (`GODOT_ANDROID_KEYSTORE_RELEASE_BASE64`).
- Simpan alias dan password sebagai secret terpisah.
- Decode keystore ke runner, set environment variable
  `GODOT_ANDROID_KEYSTORE_RELEASE_*`, lalu jalankan export.
- Jangan pernah menulis secret ke log atau ke file yang di-commit.

Untuk saat ini build dilakukan lokal di Termux; CI belum diperlukan.
