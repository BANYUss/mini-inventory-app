# Mini Inventory ERP

Aplikasi mobile manajemen inventaris gudang (modul Inventory ERP) berbasis **Flutter** dan **Supabase PostgreSQL**. Dirancang untuk membantu staf gudang memantau ketersediaan stok, melakukan mutasi barang masuk/keluar secara cepat dan atomik, melacak jejak audit transaksi, serta mengelola master data produk secara real-time dengan perlindungan autentikasi dan Row Level Security (RLS).

---

## Fitur Utama

### Fase 1 — Core Inventory
- **Ringkasan Inventaris:** Menampilkan total jenis barang (**Total SKU**) dan **Total Unit Stok** secara otomatis di bagian atas layar.
- **Pencarian Real-Time:** Filter daftar barang berdasarkan **Nama Barang** atau **Kode SKU** secara instan (*case-insensitive*).
- **Kontrol Stok Cepat (`+` / `-`):** Tambah atau kurangi stok langsung dari kartu produk dengan *optimistic UI*, proteksi *race condition*, rollback otomatis saat gagal, serta validasi agar stok tidak pernah kurang dari `0`.
- **Indikator Status Stok:** Menandai otomatis barang dengan status **Stok Aman**, **Stok Menipis** (`<= 5`), dan **Stok Habis** (`0`).
- **Full CRUD Produk:**
  - **Tambah & Edit Barang:** Formulir tervalidasi ketat (SKU otomatis huruf kapital & trim, harga `>= 0`, stok bilangan bulat `>= 0`), penanganan error SKU duplikat tanpa menutup form, serta proteksi *double-submit*.
  - **Detail & Hapus Barang:** Tampilan detail terstruktur (SKU, kategori, harga Rupiah, status stok, nilai persediaan, tanggal dibuat) beserta tombol **Edit** dan **Hapus** dengan `AlertDialog` konfirmasi.
- **Penanganan State UI Lengkap:** Mendukung state **Loading**, **Success**, **Empty** (gudang kosong / pencarian tidak ditemukan), dan **Error** (dengan tombol *Coba Lagi* & *Pull-to-Refresh*).

### Fase 2 — Autentikasi, RLS & Atomic Inventory Ledger
- **Authentication & Session Persistence (`AuthGate`):**
  - Gerbang sesi reaktif (`AuthGate`) yang memantau `onAuthStateChange` secara real-time dan mempertahankan sesi login secara otomatis di perangkat.
  - Layar `LoginScreen` mendukung mode **Masuk** dan **Daftar Akun Staf** (validasi email & password minimal 6 karakter, pemetaan error autentikasi ramah pengguna).
  - Dialog konfirmasi **Logout** yang menampilkan email staf aktif serta membersihkan state memori lokal (`ProductProvider` & `MutationProvider`) saat sesi berakhir.
- **Row Level Security (RLS):**
  - Seluruh akses tabel `products` dan `stock_mutations` dilindungi kebijakan RLS khusus role `authenticated`. Permintaan tanpa sesi aktif otomatis ditolak oleh PostgreSQL.
  - Tabel `stock_mutations` dirancang *append-only* (hanya mengizinkan `SELECT` dan `INSERT`, tanpa `UPDATE`/`DELETE`) untuk menjaga integritas jejak audit.
- **Atomic Inventory Ledger (`stock_mutations` + PostgreSQL RPC + Filter IN/OUT):**
  - Setiap penyesuaian stok (`+` / `-`) dieksekusi melalui fungsi PostgreSQL RPC `adjust_product_stock(p_product_id, p_delta, p_note)` yang memperbarui stok di `products` sekaligus menulis catatan audit ke `stock_mutations` (SKU & nama snapshot, tipe `IN`/`OUT`, selisih jumlah, `stock_before` → `stock_after`, catatan, email pelaku, dan timestamp).
  - Halaman **Riwayat Mutasi Stok** (`MutationHistoryScreen`) dilengkapi filter chip **Semua**, **Masuk (IN)**, dan **Keluar (OUT)**, *Pull-to-Refresh*, serta penanganan lengkap state Loading, Empty, dan Error.

---

## Arsitektur & Keamanan

- **Pemisahan Layer dengan Provider:** State aplikasi dipisahkan berdasarkan domain melalui `MultiProvider` (`AuthProvider`, `ProductProvider`, dan `MutationProvider`), sementara komunikasi jaringan/database dienkapsulasi di layer service (`AuthService` dan `ProductService`).
- **Optimistic UI dengan Rollback & Proteksi Concurrency Klien:** Penyesuaian stok cepat langsung memperbarui tampilan agar responsif, mengunci tombol per `productId` selama request berjalan untuk mencegah *double-tap*/*race condition*, lalu menyinkronkan dengan nilai resmi dari server atau melakukan *rollback* otomatis ke stok sebelumnya jika request gagal.
- **Transaksi Atomik di Level Database (`FOR UPDATE`):** Fungsi RPC `adjust_product_stock` menjalankan `SELECT ... FOR UPDATE` pada baris produk target sebelum menghitung stok baru dan memasukkan entri `stock_mutations`. Pendekatan ini mencegah *lost update* saat dua staf mengubah produk yang sama secara bersamaan, memblokir stok negatif di level database, serta menjamin saldo produk dan log audit selalu konsisten.
- **Keamanan Berlapis (Auth + RLS):** Akses data tidak hanya dibatasi di UI lewat `AuthGate`, tetapi juga ditegakkan langsung di PostgreSQL melalui kebijakan RLS untuk role `authenticated` dan pembatasan hak `EXECUTE` pada fungsi RPC.

---

## Tech Stack

- **Framework:** Flutter (Dart SDK `^3.14.0`)
- **Backend, Auth & Database:** Supabase PostgreSQL & Supabase Auth (`supabase_flutter`)
- **State Management:** Provider (`provider`)
- **Konfigurasi Environment:** `flutter_dotenv`
- **Formatting Mata Uang & Tanggal:** `intl`

---

## Struktur Folder

```text
.
├── supabase/
│   └── schema.sql                       # Skema SQL lengkap (tabel, RLS, & RPC atomik)
└── lib/
    ├── core/
    │   ├── theme/
    │   │   └── app_theme.dart           # Design system & tema Material 3
    │   └── utils/
    │       └── currency_formatter.dart  # Formatter mata uang Rupiah (Rp)
    ├── models/
    │   ├── product_model.dart           # Model data Product & serialisasi JSON
    │   └── stock_mutation.dart          # Model data audit StockMutation (IN/OUT)
    ├── services/
    │   ├── auth_service.dart            # Wrapper Supabase Auth (signIn, signUp, signOut)
    │   └── product_service.dart         # CRUD products, RPC adjust_product_stock & ledger
    ├── providers/
    │   ├── auth_provider.dart           # State sesi autentikasi & stream listener
    │   ├── product_provider.dart        # State inventaris, filter, optimistic UI & CRUD
    │   └── mutation_provider.dart       # State riwayat mutasi & filter ALL/IN/OUT
    ├── screens/
    │   ├── auth_gate.dart               # Gerbang navigasi reaktif berdasarkan sesi aktif
    │   ├── login_screen.dart            # Layar Masuk & Daftar Akun Staf
    │   ├── home_screen.dart             # Daftar inventaris, ringkasan, pencarian & logout
    │   ├── mutation_history_screen.dart # Layar riwayat mutasi stok (filter IN/OUT)
    │   ├── product_form_screen.dart     # Form reusable Tambah & Edit Barang
    │   └── product_detail_screen.dart   # Detail barang, Edit & Hapus (konfirmasi)
    ├── widgets/
    │   └── product_card.dart            # Kartu produk dengan tombol stok cepat (+/-)
    └── main.dart                        # Entry point, dotenv, Supabase & MultiProvider
```

---

## Setup Lokal & Menjalankan Proyek

### 1. Prasyarat
- Flutter SDK terpasang dan terkonfigurasi (`flutter doctor` tanpa error pada target device).
- Proyek aktif di [Supabase](https://supabase.com/) dengan provider **Email** diaktifkan pada menu **Authentication → Providers**.

### 2. Clone Repository & Install Dependencies

```bash
git clone <url-repository-anda>
cd mini_inventory_app
flutter pub get
```

### 3. Setup Skema Database, RLS & RPC di Supabase

1. Buka Dashboard proyek Supabase Anda, lalu masuk ke menu **SQL Editor**.
2. Buka file [`supabase/schema.sql`](supabase/schema.sql) dari repositori ini, salin seluruh isinya, dan jalankan (**Run**) di SQL Editor.
3. Script tersebut secara otomatis akan:
   - Membuat tabel `public.products` dan `public.stock_mutations` beserta constraint & indeksnya.
   - Mengaktifkan **Row Level Security (RLS)** dan membuat kebijakan akses khusus pengguna `authenticated`.
   - Membuat fungsi RPC `public.adjust_product_stock(p_product_id, p_delta, p_note)` dengan `FOR UPDATE` locking serta hak eksekusi khusus `authenticated`.

### 4. Konfigurasi Environment (`.env`)

Salin file template `.env.example` menjadi `.env`:

**Windows (PowerShell):**
```powershell
Copy-Item .env.example .env
```

**macOS / Linux:**
```bash
cp .env.example .env
```

Lalu buka `.env` dan isi dengan kredensial proyek Supabase Anda:

```env
SUPABASE_URL=https://your-project-id.supabase.co
SUPABASE_ANON_KEY=your-supabase-anon-or-publishable-key
```

> **Catatan:** File `.env` sudah terdaftar di `.gitignore` agar kredensial tidak ikut ter-commit ke GitHub.

### 5. Jalankan Aplikasi

```bash
flutter run
```

Saat pertama kali membuka aplikasi, buat akun staf baru melalui tab **Daftar Akun Staf** di layar login atau gunakan akun yang telah terdaftar di **Supabase Authentication → Users**.

### 6. Verifikasi Kode & Pengujian

```bash
flutter analyze
flutter test
```
