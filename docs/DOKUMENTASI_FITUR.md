# Dokumentasi Fitur Siaga Gizi

## 1. Ringkasan

Siaga Gizi adalah aplikasi Flutter untuk membantu skrining awal status tinggi
badan menurut umur (TB/U) pada balita usia 0-60 bulan. Aplikasi menerima data
pengukuran, menjalankan klasifikasi TensorFlow Lite di perangkat, menghitung
Z-Score TB/U, menyimpan riwayat pada Cloud Firestore, dan dapat meminta
rekomendasi tindak lanjut dari Gemini.

Hasil aplikasi merupakan informasi skrining awal, bukan diagnosis medis atau
pengganti pemeriksaan tenaga kesehatan.

## 2. Alur Penggunaan

1. Pengguna membuka aplikasi dan diarahkan ke Beranda jika sesi Firebase masih
   aktif, atau ke halaman Selamat Datang jika belum login.
2. Pengguna mendaftar atau login menggunakan email dan password.
3. Dari Beranda, pengguna dapat mencari, membuka, menghapus, atau memperbarui
   daftar riwayat analisis.
4. Tombol tambah membuka formulir pengukuran balita.
5. Setelah formulir lengkap, aplikasi menjalankan model lokal dan menampilkan
   hasil analisis.
6. Pengguna dapat meminta rekomendasi AI secara terpisah. Hasil rekomendasi
   disimpan ke riwayat ketika pengguna menekan tombol simpan.

```text
Splash
  -> sesi aktif: Beranda
  -> belum login: Selamat Datang -> Masuk / Buat Akun

Beranda -> Form Pengukuran -> Analisis lokal -> Hasil Analisis
                                      |                |
                                      |                +-> Minta rekomendasi Gemini
                                      |                +-> Simpan lokal -> sinkron ke Firestore
                                      +-> kembali ke Beranda
```

## 3. Fitur Aplikasi

### 3.1 Splash dan autentikasi

- Splash menunggu dua detik, kemudian memeriksa pengguna Firebase yang sedang
  aktif.
- Registrasi menggunakan nama, email, dan password. Setelah akun berhasil
  dibuat, pengguna diminta login.
- Login menggunakan Firebase Authentication dengan metode email/password.
- Pesan error Firebase diterjemahkan menjadi pesan yang lebih mudah dipahami.
- Pengubahan password meminta password lama untuk autentikasi ulang, lalu
  memperbarui password Firebase. Password baru minimal enam karakter dan harus
  sama dengan konfirmasinya.
- Logout mengakhiri sesi dan mengarahkan pengguna kembali ke halaman Selamat
  Datang.

### 3.2 Beranda dan riwayat

- Beranda menampilkan nama pengguna dan daftar riwayat analisis milik pengguna
  tersebut.
- Riwayat diurutkan dari tanggal terbaru.
- Pencarian mencocokkan kata kunci dengan nama anak dan menggunakan jeda
  500 milidetik sebelum penyaringan.
- Riwayat disimpan di basis data SQLite terenkripsi pada perangkat dan
  disinkronkan dengan Firestore saat internet tersedia.
- Entri yang belum tersinkron diberi label di kartu riwayat. Sinkronisasi
  dicoba kembali saat koneksi pulih dan ketika daftar dimuat ulang.
- Penghapusan riwayat meminta konfirmasi terlebih dahulu; bila offline,
  penghapusan diantrikan untuk disinkronkan kemudian.
- Beranda menampilkan state loading, kosong, error, dan berhasil.

Riwayat saat ini adalah kumpulan **analisis**, bukan profil anak yang
menggabungkan beberapa pengukuran menjadi grafik pertumbuhan.

### 3.3 Form pengukuran

Form meminta:

- Nama anak.
- Jenis kelamin.
- Usia dalam bulan, dari 0 sampai 60 bulan.
- Tinggi badan dalam sentimeter; input desimal diterima.
- Jawaban apakah pengguna tinggal di daerah 3T.

Pengguna harus memilih jenis kelamin dan jawaban 3T secara eksplisit. Tombol
Analisis baru aktif ketika nama, usia, dan tinggi valid serta kedua pilihan
tersebut sudah diisi. Usia diproses sebagai bilangan bulan; tinggi badan
menerima koma atau titik desimal.

Model TFLite dimuat saat analisis dimulai. Proses analisis menampilkan indikator
loading; hasil baru diteruskan ke halaman hasil setelah inferensi dan
perhitungan Z-Score selesai.

### 3.4 Hasil analisis

Halaman hasil menampilkan tanggal, data pengukuran, kategori TB/U, nilai
Z-Score, dan penjelasan rentang Z-Score. Halaman juga menegaskan bahwa hasil
adalah skrining awal dan perlu dikonfirmasi oleh tenaga kesehatan.

Kategori status berasal dari kelas dengan skor keluaran model tertinggi.
Nilai Z-Score dihitung terpisah dari inferensi model; keduanya tidak sedang
digunakan untuk saling mengoreksi atau memvalidasi kategori satu sama lain.

Hasil baru tidak otomatis masuk ke riwayat. Pengguna perlu menekan tombol
Simpan Hasil Analisis. Jika rekomendasi baru dibuat untuk riwayat yang sudah
tersimpan, tombol penyimpanan akan memperbarui dokumen tersebut.

### 3.5 Rekomendasi AI

- Pengguna memulai permintaan dengan menekan **Dapatkan Rekomendasi**.
- Aplikasi mengirim prompt ke Gemini menggunakan model `gemini-3.8-flash`.
- Prompt menyertakan jenis kelamin, tinggi badan, usia, dan kategori TB/U.
  Jawaban 3T menentukan apakah prompt memakai arahan umum atau arahan yang
  meminta contoh yang relevan untuk daerah 3T.
- Prompt meminta jawaban berupa HTML sederhana dengan judul dan poin untuk
  aspek gizi/nutrisi, pemantauan, dan pola asuh.
- Nama anak tidak dimasukkan ke prompt.
- Aplikasi menampilkan indikator proses, lalu merender teks HTML rekomendasi
  pada halaman tersendiri.
- Halaman rekomendasi menyediakan chat lanjutan. Sesi chat memakai konteks
  umur, jenis kelamin, tinggi, kategori TB/U, dan rekomendasi awal; nama anak
  tidak disertakan. Percakapan hanya tersimpan selama halaman tersebut terbuka.
- Chat membutuhkan internet. UI mengingatkan pengguna agar tidak mengirim
  nama lengkap, alamat, atau identitas anak.
- Gangguan server sementara seperti HTTP 503 dicoba ulang maksimal dua kali
  dengan jeda bertambah; jika tetap gagal, pengguna mendapat pesan untuk
  mencoba kembali nanti.
- Permintaan Gemini dibatasi maksimal 30 detik. Jika melewati batas, koneksi
  request ditutup dan UI menampilkan pesan agar pengguna dapat mencoba lagi.
- Fitur ini memerlukan koneksi internet. Respons kosong, API key yang ditolak,
  lokasi yang tidak didukung, dan error permintaan ditangani sebagai kegagalan
  dan ditampilkan kepada pengguna.

Rekomendasi AI bukan diagnosis maupun rencana terapi. Untuk penggunaan nyata,
isi rekomendasi perlu ditinjau tenaga kesehatan dan API key sebaiknya
ditempatkan di backend, bukan di aplikasi client.

### 3.6 Pengaturan

- Menampilkan nama dan email akun.
- Menu Ubah Password membuka alur autentikasi ulang.
- Menu Bantuan membuka WhatsApp melalui URL launcher.
- Tombol Keluar mengakhiri sesi.
- Menu Versi Aplikasi saat ini belum memiliki aksi.

## 4. Machine Learning dan Perhitungan Z-Score

### 4.1 Model klasifikasi

Aplikasi menjalankan model `assets/model.tflite` menggunakan
`tflite_flutter`. Inferensi model dilakukan secara lokal di perangkat. Input
yang diberikan ke model memiliki urutan:

1. Jenis kelamin: laki-laki `0`, perempuan `1`.
2. Usia dalam bulan yang dinormalisasi.
3. Tinggi badan dalam sentimeter yang dinormalisasi.

Usia dan tinggi dinormalisasi memakai mean dan standar deviasi hasil training
yang disimpan pada `lib/utils/constants.dart`. Keluaran model memiliki empat
kelas: Normal, Sangat Pendek, Pendek, dan Tinggi. Aplikasi memilih indeks
dengan nilai keluaran tertinggi sebagai kelas prediksi. Nilai confidence
model tidak ditampilkan pada UI.

### 4.2 Training model

Notebook training menggunakan target `Status Gizi WHO`, mengubah jenis
kelamin dan label target menjadi angka, lalu membagi data dengan
`train_test_split` sebesar 80% training dan 20% test (`random_state=42`).
SMOTE diterapkan pada data training untuk menyeimbangkan jumlah kelas.
Fitur usia dan tinggi distandardisasi menggunakan `StandardScaler`.

Arsitektur model yang didokumentasikan notebook:

```text
Input (3 fitur)
-> Dense 128, ReLU
-> Dropout 0.5
-> Dense 64, ReLU
-> Dense 4, Softmax
```

Training menggunakan Adam dengan learning rate `0.0001`,
`sparse_categorical_crossentropy`, batch size 32, maksimum 50 epoch, dan
`EarlyStopping` pada validation loss dengan patience 5 serta pemulihan bobot
terbaik. Model terlatih kemudian dikonversi ke TensorFlow Lite.

### 4.3 Evaluasi yang tercatat

Notebook mencatat hasil pada 8.117 baris test:

| Kelas | Precision | Recall | F1-score |
|---|---:|---:|---:|
| Normal | 0.9754 | 0.9412 | 0.9580 |
| Sangat Pendek | 0.9828 | 0.9928 | 0.9877 |
| Pendek | 0.8129 | 0.9709 | 0.8849 |
| Tinggi | 0.9521 | 0.9298 | 0.9408 |

Akurasi tercatat 0.9512, macro F1-score 0.9429, dan weighted F1-score
0.9519. Ini adalah hasil evaluasi notebook pada pembagian data yang tersedia,
bukan bukti validasi klinis eksternal. Secara khusus, precision kelas Pendek
lebih rendah dibanding recall-nya; performa perlu diuji lagi pada data
lapangan yang independen sebelum digunakan untuk keputusan kesehatan.

### 4.4 Z-Score TB/U

Selain model, provider memilih tabel LMS berdasarkan jenis kelamin dan usia
dalam bulan. Tabel yang disertakan mencakup usia 0 sampai 60 bulan. Untuk
parameter LMS `L`, `M`, dan `S`, rumus yang digunakan adalah:

```text
Jika L != 0: Z = ((tinggi / M)^L - 1) / (L * S)
Jika L == 0: Z = ln(tinggi / M) / S
```

Nilai dibulatkan menjadi dua angka desimal. UI menjelaskan rentang kategori
berdasarkan Z-Score: di atas +3 Tinggi; -2 sampai +3 Normal; -3 sampai -2
Pendek; di bawah -3 Sangat Pendek.

## 5. Data, Backend, dan State Management

- Firebase Authentication mengelola akun dan sesi.
- Cloud Firestore menyimpan hasil pada
  `users/{uid}/analysisHistory/{historyId}`.
- SQLite lokal menyimpan payload analisis per UID beserta status sinkronisasi
  (`pending_upsert`, `synced`, atau `pending_delete`). Kunci basis data dibuat
  acak dan disimpan melalui secure storage platform; data basis data dienkripsi
  menggunakan SQLCipher.
- Saat online, data lokal yang tertunda dikirim ke Firestore. Data yang berhasil
  dimuat dari Firestore juga dicache ke penyimpanan lokal. Saat offline, beranda
  membaca cache lokal dan perubahan baru tetap dapat disimpan di perangkat.
- Cache diisolasi menggunakan UID akun. Pengguna tetap perlu memiliki sesi akun
  yang valid untuk mengakses fitur aplikasi.
- Firestore Rules mengizinkan operasi dokumen hanya ketika pengguna sudah
  login dan UID-nya cocok dengan `userId` pada path.
- Dokumen analisis menyimpan nama, jenis kelamin, usia, tinggi, berat,
  tanggal, Z-Score, kategori, pilihan 3T, status gizi, dan rekomendasi.
- Berat saat ini belum diisi dari form dan disimpan sebagai `0`; fitur analisis
  yang berjalan menggunakan TB/U, bukan perhitungan berat badan.
- Provider mengelola state UI dan memanggil service untuk autentikasi,
  Firestore, TFLite, serta permintaan Gemini.

API key Gemini dibaca dari `.env` melalui Envied dan digunakan oleh aplikasi
client. Menyimpan key di `.env` mencegahnya masuk ke repository jika file itu
diabaikan Git, tetapi key yang tertanam pada binary aplikasi tetap berpotensi
diekstrak. Untuk rilis publik, gunakan backend/proxy dan pembatasan kuota.

## 6. Batasan dan Pengembangan Selanjutnya

- Aplikasi belum menyatukan beberapa pengukuran ke satu profil anak atau
  menampilkan grafik pertumbuhan.
- Berat badan belum menjadi input aktif.
- Klasifikasi ML dan Z-Score dihitung terpisah dan belum memiliki pemeriksaan
  konsistensi.
- Skor evaluasi notebook belum menggantikan validasi independen oleh tenaga
  kesehatan.
- Pengukuran harus dilakukan dengan prosedur yang sesuai standar yang dipakai
  tabel acuan; aplikasi tidak mengamati atau memverifikasi cara pengukuran.
- Dukungan Flutter Web belum siap: konfigurasi Firebase web belum tersedia dan
  paket TFLite yang digunakan mengandalkan `dart:ffi`.
- Menu Versi Aplikasi belum diimplementasikan.

## 7. Menjalankan dan Memvalidasi

Setup Firebase, file `.env`, dan dependensi dijelaskan pada
[README proyek](../README.md). Untuk menjalankan aplikasi pada Android:

```sh
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run
```

Pemeriksaan statis dan test form yang tersedia:

```sh
flutter analyze
flutter test test/input_child_data_page_test.dart
```

## 8. Alur Demo untuk Presentasi

1. Login dengan akun demo yang tidak berisi data pribadi nyata.
2. Tunjukkan daftar riwayat dan pencarian nama.
3. Tambahkan pengukuran contoh dan pilih jenis kelamin serta status 3T.
4. Jelaskan perbedaan prediksi TFLite lokal dan Z-Score berbasis LMS.
5. Minta rekomendasi Gemini untuk menunjukkan alur AI yang memerlukan internet.
6. Simpan hasil, kembali ke Beranda, lalu buka riwayat yang tersimpan.
7. Tutup demo dengan batasan: alat skrining awal, bukan diagnosis medis.
