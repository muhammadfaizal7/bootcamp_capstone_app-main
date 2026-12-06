# Siaga Gizi

Aplikasi Flutter untuk "Siaga Gizi: Sistem Deteksi Dini Stunting untuk Balita di Daerah 3T".

---

## 🚀 Cara Menjalankan Proyek

### 1. Prasyarat
- Pastikan Anda telah menginstal [Flutter SDK](https://docs.flutter.dev/get-started/install) di komputer Anda.
- Sebuah editor kode seperti [VS Code](https://code.visualstudio.com/) dengan ekstensi Flutter atau [Android Studio](https://developer.android.com/studio).
- Akun [Firebase](https://firebase.google.com/) untuk setup backend.

### 2. Setup Firebase
Aplikasi ini menggunakan Firebase untuk autentikasi dan database.

1. **Siapkan proyek Firebase:**
   - Buat atau pilih proyek di [Firebase Console](https://console.firebase.google.com/).
   - Aktifkan **Authentication** dengan metode **Email/Password** dan siapkan **Cloud Firestore**.
   - Aplikasi Android menggunakan package name `com.example.capstone_app`.
2. **Generate konfigurasi FlutterFire:**
   - Login dengan Firebase CLI menggunakan `firebase login`.
   - Dari root proyek, jalankan `flutterfire configure --project=<project-id> --platforms=android`.
   - Pastikan konfigurasi yang dihasilkan menunjuk ke proyek Firebase yang akan digunakan aplikasi.
3. **Terapkan Firestore Rules:**
   - Dari root proyek, jalankan `firebase deploy --only firestore:rules --project <project-id>`.
   - Rules membatasi akses riwayat analisis dan profil anak ke pengguna yang UID-nya cocok dengan pemilik path `users/{uid}/analysisHistory` dan `users/{uid}/children`.
   - Pastikan `<project-id>` benar sebelum deploy. Rules yang ada di repository belum otomatis diterapkan ke proyek Firebase.

### 3. Instal Dependensi
Buka terminal di root direktori proyek dan jalankan:
```sh
flutter pub get
```

Buat file `.env` di root proyek dengan API key Gemini:
```text
GEMINI_API_KEY=your_gemini_api_key
```

Jangan commit `.env` atau membagikan API key. Generate file environment lalu build aplikasi:
```sh
dart run build_runner build --delete-conflicting-outputs
flutter build apk --debug
```

### 4. Jalankan Aplikasi
Hubungkan perangkat Android atau jalankan emulator, lalu jalankan perintah berikut:
```sh
flutter run
```

---

## Arsitektur aplikasi

Aplikasi menggunakan `provider` untuk mengelola state dan memisahkan UI dari
service serta model data.

- `lib/screens/`: halaman dan widget UI.
- `lib/providers/`: state serta logika alur fitur.
- `lib/services/`: integrasi Firebase Authentication, Firestore, penyimpanan lokal terenkripsi, TFLite, dan Gemini.
- `lib/models/`: model data seperti `AnalysisHistory`.
- `lib/utils/`: konstanta, prompt AI, format, validasi, serta state UI.

Dokumentasi lengkap alur fitur dan tombol, Provider/state management, model
machine learning, perhitungan LMS, Gemini, sinkronisasi offline, batasan, serta
alur demo tersedia di
[Dokumentasi Fitur Siaga Gizi](docs/DOKUMENTASI_FITUR.md).