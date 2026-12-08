# Dokumentasi Teknis Siaga Gizi

Dokumen ini menjelaskan implementasi yang saat ini terdapat di repository:
alur UI, pemisahan kode, state management, analisis TB/U, penyimpanan lokal dan
cloud, serta penggunaan Gemini. Notebook training dan source aplikasi menjadi
rujukan untuk angka dan perilaku yang dicantumkan. Bagian batasan membedakan
fitur yang benar-benar berjalan dari rencana pengembangan.

## 1. Ringkasan dan ruang lingkup

Siaga Gizi adalah aplikasi Android berbasis Flutter untuk membantu skrining
awal tinggi badan menurut umur (TB/U) pada anak usia 0–60 bulan. Pengguna
memasukkan jenis kelamin, umur dalam bulan, tinggi badan, dan informasi apakah
tinggal di daerah 3T. Aplikasi menjalankan klasifikasi TensorFlow Lite di
perangkat, menghitung Z-Score TB/U dari tabel LMS, menyimpan hasil, dan
menawarkan rekomendasi serta chat lanjutan yang dihasilkan Gemini.

Fitur profil anak mengelompokkan pengukuran yang dibuat melalui profil dan
menampilkan grafik perkembangan Z-Score. Cache terenkripsi pada perangkat
memungkinkan riwayat/profil yang sudah tersimpan tetap dibaca saat offline dan
perubahan ditandai untuk sinkronisasi ke Firestore.

**Aplikasi ini adalah alat bantu skrining dan edukasi, bukan alat diagnosis,
pengganti tenaga kesehatan, atau pemberi resep/pengobatan.** Aplikasi tidak
mengukur tinggi badan secara otomatis dan tidak menjamin kualitas input yang
dimasukkan pengguna.

### Ruang lingkup versi saat ini

- Platform yang dikonfigurasi: Android.
- Jenis pengukuran yang dianalisis: panjang/tinggi badan menurut umur (TB/U).
- Rentang umur yang diterima: 0–60 bulan, dalam bilangan bulan.
- Keluaran model: Normal, Sangat Pendek, Pendek, atau Tinggi.
- Data akun: Firebase Authentication email/password.
- Data cloud: riwayat analisis dan profil anak pada Firestore.
- Data lokal: SQLite terenkripsi dengan antrean status sinkronisasi.
- AI generatif: rekomendasi awal dan percakapan lanjutan melalui Gemini; perlu
  koneksi internet.

Berat badan bukan input aktif dalam alur analisis saat ini. Dengan demikian,
fitur ini tidak menghitung BB/U, BB/TB, wasting, atau kebutuhan kalori.

## 2. Alur pengguna dan logika kontrol UI

### 2.1 Splash, welcome, dan autentikasi

1. **Splash** menampilkan layar pembuka selama sekitar dua detik, kemudian
   memeriksa sesi Firebase yang aktif.
2. Sesi yang masih aktif mengarahkan pengguna ke Beranda; jika tidak, pengguna
   masuk ke halaman Selamat Datang.
3. **Masuk** membuka formulir login email/password. Aksi **tampilkan/sembunyikan
   password** mengubah apakah karakter password terlihat.
4. Tombol **Masuk** mengirim kredensial ke Firebase Authentication. Jika
   berhasil, pengguna masuk ke Beranda; jika gagal, aplikasi menampilkan pesan
   error. Tidak ada menu lupa password pada UI saat ini.
5. **Buat Akun** membuka formulir registrasi berisi nama, email, password, dan
   konfirmasi password. Ikon mata mengubah visibilitas password. Tombol daftar
   hanya dapat digunakan setelah data dan validasi password terpenuhi.
6. Setelah akun berhasil dibuat, aplikasi menyimpan nama tampilan pada akun
   Firebase, mengakhiri sesi baru tersebut, lalu meminta pengguna login.
7. **Keluar** pada Pengaturan mengakhiri sesi Firebase dan mengarahkan pengguna
   kembali ke halaman Selamat Datang. Data cache lokal tidak otomatis dihapus
   saat logout.

Implementasi utama berada di [auth_service.dart](../lib/services/auth_service.dart),
[login_provider.dart](../lib/providers/login_provider.dart),
[register_provider.dart](../lib/providers/register_provider.dart), serta
[screens/login/](../lib/screens/login/) dan
[screens/register/](../lib/screens/register/).

### 2.2 Beranda dan riwayat analisis

- **Ikon Profil Anak/keluarga** membuka daftar profil anak.
- **Avatar/ikon Pengaturan** membuka halaman Pengaturan akun.
- **Kolom cari** menyaring nama pada daftar riwayat; input diberi jeda
  (debounce) sekitar 500 ms agar daftar tidak difilter pada setiap ketukan.
- **Tarik untuk memuat ulang** mengambil ulang riwayat, memperbarui cache, dan
  mencoba menyinkronkan operasi lokal yang tertunda saat koneksi tersedia.
- **Kartu riwayat** membuka hasil analisis yang tersimpan.
- **Hapus** pada kartu meminta konfirmasi melalui lembar aksi. **Batal**
  menutup konfirmasi; **Hapus** menghapus entri lokal dan mengantrekan
  penghapusan cloud jika perangkat offline.
- **Tombol tambah (+)** membuka formulir pengukuran mandiri tanpa menautkannya
  ke profil anak.
- Setiap kartu dapat menampilkan indikator apabila data belum tersinkron.
- Tampilan daftar memiliki state loading, kosong, error (dengan **Muat Ulang**),
  dan berhasil.

Riwayat diurutkan berdasarkan tanggal terbaru. Riwayat yang dibuat sebelum
profil anak tersedia tidak otomatis dicocokkan berdasarkan nama; hal ini
menghindari penggabungan catatan dua anak yang memiliki nama sama.

### 2.3 Profil anak dan grafik pertumbuhan

- **Tambah Anak** membuka dialog pembuatan profil.
- **Nama** dan **jenis kelamin** wajib diisi; **Batal** menutup dialog dan
  **Simpan** membuat profil pada cache lokal, lalu mencoba sinkronisasi.
- Memilih **kartu profil** membuka detail profil.
- **Tarik untuk memuat ulang** pada daftar/detail mencoba mengambil data terbaru
  dan menyinkronkan antrean saat online.
- **Muat Ulang** pada layar error mengulangi pemuatan profil.
- **Catat Pengukuran** membuka formulir analisis dengan nama dan jenis kelamin
  berasal dari profil; pengguna mengisi umur, tinggi, dan status 3T untuk
  pengukuran tersebut.
- Hasil yang dibuat dari alur profil menyimpan `childId`. Detail menampilkan
  status/pengukuran terkait dan grafik Z-Score TB/U berdasarkan umur.

Grafik menampilkan titik hasil ukur anak dan garis batas Z-Score pada skala
yang disediakan aplikasi. Grafik bukan kurva pertumbuhan WHO lengkap dan hanya
menampilkan pengukuran yang memiliki `childId`. Pengukuran mandiri maupun
riwayat lama tidak muncul di grafik. Belum tersedia aksi edit atau hapus profil
anak.

### 2.4 Form pengukuran dan analisis

| Input | Aturan/perilaku |
|---|---|
| Nama anak | Wajib untuk pengukuran mandiri; pada alur profil diisi dari profil. |
| Jenis kelamin | Harus dipilih; menjadi input model dan pemilih tabel LMS. |
| Umur | Bilangan bulan 0–60. |
| Tinggi badan | Angka positif dalam cm; input desimal menerima koma atau titik. |
| Tinggal di daerah 3T | Harus dijawab; dipakai untuk menyesuaikan arahan prompt Gemini, bukan input model ML. |

Tombol **Analisis** menjalankan validasi formulir. Jika valid, provider
menyiapkan data, meminta inferensi ke model TFLite lokal, menghitung Z-Score
dari LMS, lalu membuka halaman hasil. Aplikasi menampilkan indikator selama
proses analisis. Model tidak membutuhkan internet untuk inferensi.

Pada alur profil, nama dan jenis kelamin tidak dipilih ulang; identitas profil
ditautkan dengan `childId`, bukan dengan pencocokan string nama.

### 2.5 Hasil, simpan, dan rekomendasi

- Halaman hasil memperlihatkan data input, kategori prediksi, Z-Score, tanggal,
  dan penjelasan bahwa hasil bukan diagnosis.
- **Simpan Hasil Analisis** menyimpan hasil ke database lokal terlebih dahulu,
  kemudian mencoba mengirim ke Firestore. Jika offline, record tetap lokal
  dengan status menunggu sinkronisasi.
- **Simpan Ulang/perbarui** pada hasil yang telah tersimpan memperbarui record
  yang sama, bukan membuat salinan baru.
- **Dapatkan Rekomendasi** mengirim permintaan kepada Gemini. Selama permintaan
  berlangsung, UI menyediakan **Batalkan**. Jika berhasil, tombol
  **Lihat Rekomendasi** membuka halaman rekomendasi dan chat.
- Jika request gagal, aplikasi menampilkan pesan error agar pengguna dapat
  mencoba kembali. Membatalkan menutup request; tidak ada batas waktu tetap
  yang secara otomatis membatalkan request Gemini.

Rekomendasi tidak otomatis menjadikan hasil tersimpan. Untuk menyimpan atau
memperbarui rekomendasi pada riwayat, pengguna menekan tombol simpan.

### 2.6 Rekomendasi dan chat AI

- Halaman rekomendasi merender konten HTML yang dikembalikan Gemini.
- Kolom chat menerima pertanyaan lanjutan; tombol **Kirim** atau aksi kirim
  keyboard mengirim pesan. Jawaban ditambahkan ke percakapan.
- Tombol **Batalkan** menghentikan request yang masih berjalan dan
  mengembalikan pesan yang belum terkirim ke kolom input.
- Konteks chat mencakup data pengukuran, kategori, status 3T, rekomendasi awal,
  serta percakapan pada halaman yang sedang terbuka.
- Riwayat chat hanya berada di memori halaman; chat tidak disimpan ke SQLite
  ataupun Firestore. Keluar/menutup halaman menghilangkan sesi percakapan.
- Nama anak tidak disertakan secara otomatis dalam prompt awal atau konteks
  terstruktur. Namun, pengguna tetap dapat mengetik informasi identitas sendiri
  di kolom chat; input chat tidak boleh memuat nama lengkap, alamat, atau data
  pribadi lainnya.

Detail privasi dan batasan AI ada di bagian [Penggunaan Gemini](#7-penggunaan-gemini).

### 2.7 Pengaturan akun

- **Ubah Password** membuka formulir password lama, password baru, dan
  konfirmasi. Ikon mata menampilkan/menyembunyikan karakter.
- **Simpan/Perbarui Password** memerlukan seluruh input, password baru minimal
  enam karakter, dan kecocokan konfirmasi. Firebase melakukan autentikasi ulang
  memakai password lama sebelum mengubah password akun.
- **Bantuan** membuka WhatsApp melalui URL launcher.
- **Versi Aplikasi** saat ini hanya item tampilan dan belum menjalankan aksi.
- **Keluar** mengakhiri sesi Firebase. Jika proses logout gagal, alur tidak
  berpura-pura berhasil.

## 3. Arsitektur aplikasi

### 3.1 Gambaran alur data

```text
Pengguna
  |
  v
Flutter UI (screens/widgets)
  |  input/action            ^ state/perubahan
  v                          |
Provider / ChangeNotifier (alur fitur & state UI)
  |              |                    |
  v              v                    v
TFLite lokal   Services             Gemini API
  |             |                    ^
  |             +--> Firebase Auth   | internet
  |             +--> Firestore ------+
  |             +--> SQLCipher lokal
  |                    |
  +--> label prediksi  +--> antrean sinkronisasi saat online
  +--> perhitungan LMS
            |
            v
       Halaman hasil
```

TFLite dan perhitungan LMS berjalan di perangkat. Firebase Authentication,
Firestore, dan Gemini adalah layanan jaringan. Penyimpanan lokal menjadi cache
dan antrean perubahan; sinkronisasi bukan mekanisme konflik multi-perangkat
yang canggih.

### 3.2 Lapisan dan tanggung jawab

| Area | Tanggung jawab |
|---|---|
| `lib/screens/` | Halaman, formulir, navigasi, dan presentasi state. |
| `lib/widgets/` | Komponen UI yang dapat digunakan kembali. |
| `lib/providers/` | Validasi/alur fitur, pemanggilan service, dan notifikasi perubahan state. |
| `lib/services/` | Firebase Auth, Firestore, penyimpanan SQLCipher, model TFLite, dan Gemini. |
| `lib/models/` | Bentuk data domain seperti riwayat analisis dan profil anak. |
| `lib/utils/` | State UI, prompt, konstanta preprocessing/LMS, format tanggal, tema, dan utilitas. |
| `assets/` | Model TFLite, gambar, dan aset UI yang digunakan aplikasi. |
| `notebook/` | Notebook penggabungan/validasi data dan eksperimen pelatihan model; bukan kode inferensi runtime. |

Bootstrap ada di [main.dart](../lib/main.dart) dan komposisi aplikasi di
[app.dart](../lib/app.dart). App menginisialisasi Firebase, format tanggal
Indonesia (`id_ID`), orientasi portrait, dependency Provider, dan tema.
Navigasi menggunakan `Navigator` dengan `MaterialPageRoute`; bukan router
bernama atau sistem deep-link internal.

`services/` berisi integrasi eksternal, sedangkan alur presentasi dan aksi UI
berada pada provider. Layar profil/grafik juga menggunakan `FutureBuilder`
untuk pemuatan asynchronous. Beberapa model/widget lama masih ada di folder
kode, tetapi keberadaan file saja tidak berarti model tersebut menjadi alur
ML aktif; klasifikasi runtime yang digunakan adalah aset TFLite yang dijelaskan
di bagian 5.

## 4. State management

### 4.1 Provider dan ChangeNotifier

Aplikasi memakai package **Provider**:

- `Provider<T>` untuk menyediakan service/dependency yang tidak perlu
  memancarkan state UI.
- `ChangeNotifierProvider<T>` untuk menyediakan objek provider dan memicu
  rebuild saat `notifyListeners()` dipanggil.
- `context.read<T>()` untuk mengambil dependency atau menjalankan aksi tanpa
  membuat widget mendengarkan semua perubahan.
- `context.watch<T>()` dan `Consumer<T>` untuk membangun ulang bagian UI yang
  menggunakan state provider.

Penyediaan dependency dan provider awal ada di
[main.dart](../lib/main.dart). Provider menerima service yang dibutuhkan melalui
constructor sehingga UI tidak langsung mengelola koneksi Firebase, database,
atau model ML.

### 4.2 Bentuk state dan siklus umum

`UiState<T>` adalah sealed state generik dengan variasi seperti **None**,
**Loading**, **Success**, **Error**, dan **Empty**. Pola ini membuat layar dapat
membedakan proses berlangsung, hasil tersedia, daftar kosong, dan kegagalan.
Sebagian provider menggunakan state tersebut; tidak semua state lokal
dipaksa menjadi satu pola.

Pola umum:

```text
aksi UI -> provider memvalidasi -> state Loading
        -> service menjalankan operasi
        -> Success/Empty atau Error -> notifyListeners -> UI rebuild
```

State yang tidak dimasukkan ke `UiState` masih dikelola oleh `StatefulWidget`,
controller input, atau `FutureBuilder`, contohnya:

- teks dan visibilitas password pada formulir;
- input chat dan indikator pesan yang sedang diproses;
- pembacaan profil anak/grafik melalui `FutureBuilder`;
- status lokal halaman yang hanya berlaku selama route tersebut terbuka.

State tampilan bukan penyimpanan permanen. Riwayat/profil disimpan melalui
service lokal/cloud; sesi chat tidak dipersistenkan. Kode terkait dapat
ditelusuri pada [ui_state.dart](../lib/utils/ui_state.dart), direktori
[providers/](../lib/providers/), dan [services/](../lib/services/).

## 5. Machine learning dan statistik pertumbuhan

### 5.1 Model yang benar-benar digunakan

**Model runtime bukan KNN dan bukan Decision Tree.** Notebook menggunakan
supervised learning berupa neural network feed-forward/MLP (Multi-Layer
Perceptron) yang dibuat dengan Keras/TensorFlow, lalu diekspor sebagai
`assets/model.tflite`.

MLP mempelajari bobot antar-layer dari contoh berlabel. Layer Dense memakai
transformasi linear dan aktivasi ReLU; proses optimisasi memperbarui bobot
berdasarkan loss melalui backpropagation dan Adam. Layer Softmax menghasilkan
skor untuk empat kelas. KNN membandingkan tetangga data, sedangkan Decision
Tree membagi data dengan aturan bercabang—keduanya bukan arsitektur notebook
ini.

### 5.2 Input dan inferensi pada perangkat

Fitur model:

1. Jenis kelamin (`0` laki-laki, `1` perempuan).
2. Umur dalam bulan.
3. Tinggi badan dalam sentimeter.

Umur dan tinggi menggunakan standardisasi dari mean/standar deviasi yang
disimpan di [constants.dart](../lib/utils/constants.dart). Urutan tensor dan
pemetaan indeks kelas ditangani oleh
[tf_lite_service.dart](../lib/services/tf_lite_service.dart). Runtime memilih
kelas dengan output terbesar (`argmax`); nilai probabilitas/confidence tidak
ditampilkan. Inferensi menggunakan `tflite_flutter` dan berjalan lokal.

Kelas keluaran aplikasi adalah Normal, Sangat Pendek, Pendek, dan Tinggi.
Keputusan model dan nilai Z-Score LMS dihitung secara terpisah: aplikasi tidak
menggunakan hasil LMS untuk mengoreksi output neural network, atau sebaliknya.

### 5.3 Dataset dan proses training yang terdokumentasi

Notebook persiapan menggabungkan `stunting_wasting_dataset.csv` dan
`data_balita.csv`, menormalkan ejaan label, menghapus kolom yang tidak dipakai
(berat/wasting), serta menghapus baris duplikat. Notebook memuat tabel
length/height-for-age WHO untuk anak laki-laki/perempuan usia 0–2 dan 2–5
tahun; nilai LMS dihitung dari tinggi dan umur, kemudian label status
ditetapkan dari Z-Score tersebut. Sebelum label lama dibuang, notebook
mencatat 353 ketidaksesuaian antara status sumber dan status hasil aturan WHO.

Notebook training mencatat 40.755 data setelah tahapan awal dan menghapus
174 duplikat lebih lanjut, sehingga 40.581 data digunakan. Z-Score disimpan
sebagai informasi validasi/target pembentukan label, tetapi kolom `Z-score WHO`
tidak dipakai sebagai fitur model. Fitur model tetap jenis kelamin, umur, dan
tinggi; targetnya `Status Gizi WHO`.

Data dibagi secara acak: 80% training dan 20% test dengan `random_state=42`
(8.117 baris test). Label jenis kelamin dan kelas di-encode menjadi angka.
SMOTE diterapkan pada training set untuk menyeimbangkan kelas sebelum
standardisasi fitur umur dan tinggi. Urutan arsitektur:

```text
3 fitur
  -> Dense(128, ReLU)
  -> Dropout(0.5)
  -> Dense(64, ReLU)
  -> Dense(4, Softmax)
```

Training menggunakan Adam (`learning_rate=0.0001`),
`sparse_categorical_crossentropy`, batch size 32, maksimum 50 epoch, serta
`EarlyStopping` pada `val_loss` dengan patience 5 dan pemulihan bobot terbaik.
Notebook menggunakan validation split pada data training hasil SMOTE.

### 5.4 Hasil evaluasi notebook

Notebook melaporkan evaluasi pada test set 8.117 baris:

| Kelas | Precision | Recall | F1-score |
|---|---:|---:|---:|
| Normal | 0.9754 | 0.9412 | 0.9580 |
| Sangat Pendek | 0.9828 | 0.9928 | 0.9877 |
| Pendek | 0.8129 | 0.9709 | 0.8849 |
| Tinggi | 0.9521 | 0.9298 | 0.9408 |

Akurasi tercatat **0.9512**, macro F1 **0.9429**, dan weighted F1 **0.9519**.
Precision kelas Pendek (0.8129) lebih rendah daripada recall kelas tersebut.
Angka ini menggambarkan evaluasi internal pada split notebook, bukan akurasi
yang dijamin pada populasi lain, perangkat berbeda, atau praktik lapangan.

Keterbatasan metodologi yang penting untuk presentasi:

- Notebook tidak menunjukkan validasi eksternal oleh tenaga kesehatan atau
  pengujian prospektif pada lokasi 3T.
- Sumber, cara pengumpulan, dan keterwakilan populasi dataset tidak
  didokumentasikan cukup rinci di repository untuk memastikan generalisasi.
- Split acak bukan validasi berdasarkan anak/lokasi/waktu yang terpisah.
- SMOTE diterapkan pada fitur yang memuat gender hasil encoding biner; teknik
  tersebut dapat membuat nilai gender sintetis di antara 0 dan 1 yang tidak
  muncul pada input aplikasi.
- Model tidak menampilkan confidence terkalibrasi ataupun alasan prediksi.

Karena itu, skor notebook bukan klaim kinerja klinis dan tidak boleh menjadi
satu-satunya dasar keputusan kesehatan.

### 5.5 Z-Score LMS (perhitungan terpisah dari ML)

Provider memilih tabel LMS berdasarkan jenis kelamin dan umur bulan. Untuk
parameter `L` (Box-Cox), `M` (median), dan `S` (koefisien variasi), rumusnya:

```text
Jika L != 0: Z = ((X / M)^L - 1) / (L * S)
Jika L == 0: Z = ln(X / M) / S
```

`X` adalah tinggi input dalam sentimeter. Tabel untuk anak laki-laki dan
perempuan tersedia per bulan dari 0 sampai 60 pada
[lms_boy_constants.dart](../lib/utils/lms_boy_constants.dart) dan
[lms_girl_constants.dart](../lib/utils/lms_girl_constants.dart). Provider
analisis memilih parameter bulan yang sesuai dan membulatkan nilai untuk
ditampilkan.

Notebook membentuk label status dengan aturan: Z < -3 Sangat Pendek,
-3 <= Z < -2 Pendek, -2 <= Z <= +3 Normal, dan Z > +3 Tinggi. Pada aplikasi,
prediksi status runtime berasal dari MLP; rumus LMS menghasilkan angka
Z-Score tersendiri. UI menggunakan rentang tersebut untuk membantu
menafsirkan nilai, bukan sebagai langkah pascapemrosesan model.

Tabel LMS adalah rujukan statistik untuk TB/U, bukan model machine learning
yang dilatih oleh aplikasi. Aplikasi tidak memeriksa tanggal lahir/umur dalam
hari, tidak memilih prosedur panjang badan terlentang versus tinggi berdiri,
dan tidak mengamati teknik pengukuran pengguna.

## 6. Penyimpanan lokal, Firestore, dan sinkronisasi

### 6.1 Autentikasi dan lokasi data cloud

- Firebase Authentication mengelola akun dengan email/password.
- Riwayat analisis berada di
  `users/{uid}/analysisHistory/{historyId}`.
- Profil anak berada di `users/{uid}/children/{childId}`.
- Data riwayat memuat informasi pengukuran, hasil analisis, tanggal, status 3T,
  dan rekomendasi jika sudah diminta/disimpan. Nama anak termasuk data yang
  disimpan pada riwayat/profil.
- Hasil dari profil menyertakan `childId` opsional untuk menghubungkan hasil
  dengan profil. Dokumen lama tetap dapat dibaca tanpa `childId`.

Rules repository membatasi akses path tersebut kepada pengguna login dengan
UID yang cocok dengan pemilik path. Rules perlu benar-benar dipublikasikan ke
proyek Firebase yang digunakan; keberadaan `firestore.rules` lokal saja tidak
mengubah aturan cloud. Lihat [firestore.rules](../firestore.rules) dan
konfigurasi [firebase.json](../firebase.json).

### 6.2 Cache lokal terenkripsi

Service [offline_analysis_store.dart](../lib/services/offline_analysis_store.dart)
menggunakan SQLite SQLCipher. Kunci database dibuat acak dan disimpan melalui
`flutter_secure_storage`; data database dienkripsi. Data lokal diberi UID
pemilik agar cache antar akun tidak tercampur.

Skema versi 2 menambahkan tabel `child_profiles`. Migrasi dari versi sebelumnya
mempertahankan tabel/riwayat analisis yang ada. Status operasi data yang
digunakan antara lain:

- `pending_upsert`: perubahan lokal menunggu dibuat/diperbarui di cloud.
- `synced`: perubahan berhasil tersinkron.
- `pending_delete`: penghapusan lokal menunggu diterapkan ke cloud.

Alur sederhananya: simpan/hapus lokal terlebih dahulu, lalu kirim perubahan
tertunda ketika ada koneksi. Data cloud yang berhasil dibaca juga dicache
lokal. Jika offline, pengguna dapat membaca cache dan menyimpan perubahan
lokal untuk sinkronisasi berikutnya.

### 6.3 Batas sinkronisasi dan akses

- Pemeriksaan konektivitas menunjukkan jenis koneksi perangkat; koneksi Wi-Fi
  atau seluler tidak menjamin internet/Firestore dapat dijangkau.
- Kegagalan akses cloud tetap mungkin terjadi (misalnya rules belum dideploy,
  jaringan putus, atau izin ditolak). Cache lokal dapat ditampilkan jika
  tersedia.
- Sinkronisasi adalah antrean upsert/delete sederhana, bukan sistem
  penyelesaian konflik multi-perangkat yang memiliki merge policy.
- Data lokal tidak dihapus saat logout; pengguna perlu memperlakukan perangkat
  sebagai perangkat pribadi dan mengelola data aplikasi sesuai kebijakan
  produk.
- Firestore Rules memeriksa kepemilikan berdasarkan UID; aturan database perlu
  ditinjau sebelum menyimpan data kesehatan nyata dan sebaiknya menambahkan
  validasi skema/ukuran field sesuai kebutuhan produksi.

Implementasi cloud berada di
[firestore_service.dart](../lib/services/firestore_service.dart); alur
riwayat/profil dikoordinasikan oleh provider terkait.

## 7. Penggunaan Gemini

### 7.1 Rekomendasi awal

Provider mengirim prompt melalui package `google_generative_ai` ke model
`gemini-3.8-flash`, dengan `gemini-3.5-flash-lite` sebagai model cadangan saat
terjadi pembatasan kuota atau gangguan layanan/model. Model cadangan lebih ringan
untuk membantu mengurangi waktu tunggu. Prompt memasukkan jenis kelamin, umur,
tinggi, kategori hasil, dan jawaban 3T. Informasi 3T mengarahkan model agar
memberi contoh yang lebih relevan; aplikasi tidak mengirim lokasi geografis
spesifik atau sumber layanan lokal yang telah diverifikasi. Nama anak tidak
ditambahkan ke prompt.

System instruction meminta jawaban dalam HTML sederhana agar dapat dirender di
halaman rekomendasi. Respons generatif dapat keliru, tidak konsisten, atau
kurang sesuai konteks lokal. Konten tidak boleh dianggap sebagai diagnosis,
resep, atau pengganti konsultasi tenaga kesehatan.

### 7.2 Chat lanjutan dan privasi

Chat memakai data skrining serta rekomendasi awal sebagai konteks, lalu
menyertakan percakapan yang sedang aktif untuk pertanyaan berikutnya. Chat
mengirim pesan ke layanan Google melalui internet dan tidak disimpan sebagai
riwayat permanen aplikasi. UI mengingatkan pengguna agar tidak mengirim
identitas anak; namun aplikasi tidak dapat mencegah pengguna mengetiknya
sendiri.

### 7.3 Retry, pembatalan, dan konfigurasi

Gangguan HTTP 500, 502, 503, dan 504 dicoba ulang sampai tiga percobaan total
(maksimal dua retry), dengan jeda bertambah. HTTP 429 langsung mencoba model
cadangan agar retry tidak memperlama permintaan yang terkena kuota. HTTP 404
juga mencoba model cadangan. Tidak ada timeout tetap. Tombol **Batalkan**
menutup koneksi request yang sedang berlangsung dan memberi pengguna jalan
keluar dari loading lama. Detail mekanisme retry dan fallback ada di
[gemini_retry.dart](../lib/utils/gemini_retry.dart).
Fallback tidak menambah kuota project/API key; jika kuota bersama habis, kedua
model tetap dapat ditolak sampai kuota tersedia kembali atau konfigurasi kuota
diubah.

API key dibaca melalui Envied dari `.env` saat build. Mengabaikan file `.env`
dari Git mencegah key sumber tertulis di repository, tetapi key yang
ditanamkan pada aplikasi client tetap dapat diekstrak dari binary. Untuk rilis
publik, pindahkan panggilan Gemini ke backend/proxy yang mengendalikan
autentikasi, kuota, logging, dan pembatasan penyalahgunaan.

## 8. Setup dan menjalankan aplikasi

Prasyarat: Flutter SDK yang sesuai dengan batas SDK pada `pubspec.yaml`,
Android SDK/emulator atau perangkat Android, Firebase CLI, dan FlutterFire CLI.

1. Siapkan Firebase Authentication (Email/Password) dan Cloud Firestore.
2. Dari root proyek, konfigurasi platform Android:

   ```sh
   flutterfire configure --project=<project-id> --platforms=android
   ```

3. Buat `.env` pada root proyek:

   ```text
   GEMINI_API_KEY=your_gemini_api_key
   ```

   Jangan commit `.env` atau membagikan Gemini API key.
4. Install dependency dan generate file Envied:

   ```sh
   flutter pub get
   dart run build_runner build --delete-conflicting-outputs
   ```

5. Publikasikan Firestore Rules ke proyek yang benar:

   ```sh
   firebase deploy --only firestore:rules --project <project-id>
   ```

   Rules harus mencakup kedua path milik pengguna, `analysisHistory` dan
   `children`. Periksa proyek target sebelum deploy; deploy ke Firebase adalah
   perubahan pada layanan cloud.
6. Jalankan pada Android:

   ```sh
   flutter run
   ```

Konfigurasi Firebase saat ini hanya menyediakan Android. Flutter Web/iOS/desktop
belum siap; lihat batasan platform di bawah. Instruksi setup proyek juga ada di
[README.md](../README.md).

## 9. Pengujian dan pemeriksaan

Test yang tersedia mencakup validasi formulir pengukuran,
grafik/profil-pertumbuhan, perilaku retry Gemini, dan UI chat rekomendasi.
Contoh menjalankan pemeriksaan:

```sh
flutter analyze
flutter test test/input_child_data_page_test.dart
flutter test test/child_growth_test.dart
flutter test test/gemini_retry_test.dart
flutter test test/personalized_recommendation_page_test.dart
```

`test/widget_test.dart` saat ini masih berisi smoke test counter bawaan Flutter
yang mengharapkan teks `0`/`1`; itu bukan test fitur Siaga Gizi dan tidak
merepresentasikan aplikasi yang memerlukan Firebase. Perbarui test tersebut
sebelum menganggap `flutter test` penuh sebagai gate CI yang valid.

## 10. Batasan dan prioritas pengembangan

### Batasan fungsional/teknis saat ini

- Skrining hanya untuk TB/U usia 0–60 bulan; bukan diagnosis dan bukan penilaian
  seluruh indikator gizi.
- Berat badan tidak menjadi input aktif dan payload lama dapat memuat nilai
  `0`; tidak ada analisis BB/U, BB/TB, wasting, atau obesitas.
- Aplikasi tidak memverifikasi alat, postur, tanggal lahir, umur dalam hari,
  maupun protokol pengukuran panjang/tinggi.
- Model belum dibuktikan melalui validasi eksternal atau studi lapangan
  independen. Distribusi dataset bisa berbeda dari pengguna aplikasi.
- Output ML dan Z-Score tidak saling memvalidasi; confidence tidak disajikan.
- AI memerlukan internet, dapat lambat/gagal, dan tidak memiliki jaminan
  kebenaran. Rekomendasi 3T tidak berbasis direktori layanan atau materi lokal
  yang diverifikasi.
- Chat tidak persisten dan API key client bukan rahasia yang aman untuk rilis.
- Belum ada edit/hapus profil anak, tautkan manual riwayat lama, ekspor laporan,
  pengingat pemantauan, atau peran tenaga kesehatan.
- Cache offline membutuhkan login untuk digunakan; sinkronisasi tidak
  menyelesaikan konflik lintas perangkat secara komprehensif.
- Flutter Web tidak tersedia karena Firebase Web belum dikonfigurasi dan
  integrasi `tflite_flutter` yang digunakan bergantung pada `dart:ffi`.
- Firebase options repository hanya mengonfigurasi Android; target iOS dan
  desktop belum dikonfigurasi.
- Menu Versi Aplikasi belum beraksi; layar saat ini dikunci ke orientasi
  portrait.

### Prioritas pengembangan yang disarankan

1. **Validasi klinis dan tata kelola data**: dokumentasikan sumber/izin dataset,
   lakukan evaluasi independen dan uji berdasarkan subjek/lokasi, minta tinjauan
   tenaga kesehatan, serta tetapkan kebijakan consent, retensi, dan penghapusan
   data anak.
2. **Keamanan AI produksi**: pindahkan key ke backend, batasi request/kuota,
   sanitasi HTML yang dirender, tambahkan telemetry tanpa data identitas, dan
   tinjau respons dengan ahli.
3. **Kualitas pengukuran**: pandu prosedur ukur, tangani jenis pengukuran
   terlentang/berdiri secara eksplisit, validasi rentang input, dan cegah
   pengguna menyamakan prediksi ML dengan konfirmasi klinis.
4. **Pemantauan pertumbuhan**: tanggal lahir atau umur yang lebih presisi,
   edit/hapus profil, tautkan histori lama dengan persetujuan, ekspor laporan,
   dan deteksi perubahan yang perlu dirujuk.
5. **Konteks 3T**: konten offline yang sudah ditinjau, sumber layanan lokal
   tervalidasi, mode hemat data, serta alur edukasi yang tetap berguna tanpa
   Gemini.
6. **Kematangan teknis**: resolusi konflik sync, penanganan kegagalan
   sinkronisasi yang dapat ditindaklanjuti, aksesibilitas, dukungan platform
   tambahan, dan test integrasi yang tidak bergantung pada Firebase production.

## 11. Alur demo portofolio

1. Gunakan akun demo dan data sintetis; jangan tampilkan data pribadi anak.
2. Tunjukkan login, Beranda, pencarian, dan status sinkronisasi riwayat.
3. Buat profil anak, lalu catat pengukuran dari profil.
4. Tunjukkan kategori model TFLite dan Z-Score LMS sebagai dua keluaran
   terpisah.
5. Perlihatkan grafik profil dan jelaskan bahwa titik grafik berasal dari
   pengukuran yang ditautkan dengan `childId`.
6. Minta rekomendasi dan lanjutkan satu pertanyaan chat jika koneksi tersedia.
7. Simpan hasil, tunjukkan batasan AI/ML dan disclaimer medis.
8. Jelaskan offline cache, kebutuhan Firestore Rules, serta rencana validasi
   sebelum produk dipakai untuk keputusan nyata.
