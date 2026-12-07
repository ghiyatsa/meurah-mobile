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
