# Meurah Mobile

Aplikasi Flutter Android untuk chat akademik Meurah. Aplikasi memakai API
FastAPI yang sama dengan frontend web: chat streaming, feedback, login Google,
dan riwayat percakapan. Tanpa login, percakapan hanya berada di memori aplikasi
dan tidak disimpan.

## Menjalankan

```sh
cd mobile
flutter pub get
flutter run
```

API bawaan mengarah ke `https://api-meurah.ghiyatsa.web.id/api`. Untuk backend lain,
berikan alamat API saat menjalankan aplikasi:

```sh
flutter run --dart-define=API_BASE_URL=https://alamat-api-anda
```

## Pemeriksaan

```sh
flutter analyze
flutter test
```

## Login Google

Backend harus mengaktifkan `GOOGLE_CLIENT_ID`. Aplikasi mengambil web OAuth
client ID dari `GET /auth/config`, lalu mengirim ID token Google ke
`POST /auth/google`. Cookie sesi disimpan di penyimpanan terenkripsi Android
agar riwayat dapat dibuka kembali.

**Android:** daftarkan OAuth client jenis Android dengan package
`com.ghiyatsa.meurah_mobile` dan SHA-1 sertifikat debug serta rilis. Web client
ID harus sama dengan nilai `GOOGLE_CLIENT_ID` backend. Plugin Flutter memakai
web client ID itu untuk meminta ID token bagi server.

Sidik sertifikat yang dipakai build ini (Google Cloud Console → Credentials →
OAuth client ID → Android):

| Build | SHA-1 | SHA-256 |
|---|---|---|
| Rilis | `65:99:48:D0:F9:F6:04:87:AE:71:EF:80:C2:FB:B1:70:46:5C:7B:2E` | `8D:21:50:F9:03:8C:20:6F:DE:E0:49:AB:22:45:80:45:C0:97:1E:1B:48:A6:FC:14:0A:8E:BB:0D:E3:9B:38:B9` |
| Debug | `0E:67:22:A6:46:57:19:EC:92:F5:22:7E:60:32:4A:4F:8E:B4:80:CD` | `66:D3:6D:FF:BF:68:51:85:A9:45:01:FC:6C:96:93:D8:74:E3:B3:09:B6:17:EA:58:F2:26:4D:32:BC:31:45:A9` |

Jika tombol masuk gagal dengan kode `10` (`DEVELOPER_ERROR`) atau
`PlatformException(sign_in_failed)`, hampir selalu package/SHA-1 build yang
terpasang belum terdaftar. Daftarkan ulang, tunggu ±5 menit, lalu pasang ulang
APK. Pesan "Google tidak mengirim token masuk" berarti `serverClientId` bukan
web client ID yang dipakai backend.

## Build rilis Android

Build release hanya memakai upload keystore yang disediakan lewat environment
lokal; keystore dan kata sandinya jangan dimasukkan ke Git. Atur
`MEURAH_UPLOAD_STORE_FILE`, `MEURAH_UPLOAD_STORE_PASSWORD`,
`MEURAH_UPLOAD_KEY_ALIAS`, dan `MEURAH_UPLOAD_KEY_PASSWORD`, lalu jalankan:

```sh
flutter build appbundle --release
```

Tanpa keempat nilai tersebut, Gradle menghentikan build release agar artefak
bertanda tangan debug tidak terpakai untuk distribusi. SHA-1 dan SHA-256 dari
keystore rilis juga harus didaftarkan pada OAuth client Android di Google Cloud.
