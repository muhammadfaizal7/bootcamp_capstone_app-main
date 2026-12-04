# capstone_app

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

---

# Proyek Capstone Siaga Gizi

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
   - Perintah ini menghasilkan `lib/firebase_options.dart` dan `android/app/google-services.json`. File tersebut bersifat lokal dan tidak disimpan di Git.
3. **Terapkan Firestore Rules:**
   - Dari root proyek, jalankan `firebase deploy --only firestore:rules --project <project-id>`.
   - Rules membatasi akses riwayat analisis ke pengguna yang UID-nya cocok dengan pemilik path `users/{uid}/analysisHistory`.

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

## 📦 State Management (Provider)

Aplikasi ini menggunakan `provider` untuk state management, memisahkan UI dari logika bisnis.

- **Providers:** Terletak di `lib/providers/`. Setiap file mengelola state untuk domain tertentu (misalnya, `AuthProvider` untuk autentikasi, `ChildProvider` untuk data anak).
- **Models:** Terletak di `lib/models/`. Ini adalah kelas data murni (misalnya, `UserModel`, `ChildModel`).
- **Services:** Terletak di `lib/services/`. Kelas-kelas ini menangani komunikasi dengan layanan eksternal seperti Firebase.
- **UI (Screens):** Terletak di `lib/screens/`. Widget ini "mendengarkan" perubahan dari Provider dan memperbarui UI sesuai kebutuhan.

### Alur Kerja Provider (Contoh: Login)
1.  **UI (`login_screen.dart`):** Memanggil metode `login()` dari `AuthProvider`.
    ```dart
    Provider.of<AuthProvider>(context, listen: false).login(email, password);
    ```
2.  **Provider (`auth_provider.dart`):** Metode `login()` memanggil `AuthService` untuk berinteraksi dengan Firebase. Setelah berhasil, ia memperbarui state internal dan memanggil `notifyListeners()`.
3.  **UI (`app.dart`):** `Consumer` atau `Provider.of` yang mendengarkan `AuthProvider` akan otomatis membangun ulang UI, misalnya, mengarahkan pengguna dari `LoginScreen` ke `HomeScreen`.