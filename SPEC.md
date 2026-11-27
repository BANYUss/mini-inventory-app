# SPEC: Mini Inventory ERP (Mobile)

## 1. Ringkasan Proyek
Aplikasi mobile manajemen inventaris gudang (modul Inventory ERP) untuk staf gudang. Terhubung langsung ke database PostgreSQL di Supabase secara real-time.

## 2. Tech Stack & Standar Arsitektur
- **Framework:** Flutter (Dart)
- **Backend & Database:** Supabase (`supabase_flutter`)
- **State Management:** Provider (`provider`)
- **Struktur Folder (`lib/`):**
  - `models/` — Cetakan objek data (`product_model.dart`)
  - `services/` — Query langsung ke Supabase (`product_service.dart`)
  - `providers/` — Manajemen state, loading, error, dan filter (`product_provider.dart`)
  - `screens/` — Halaman utama (`home_screen.dart`, `product_form_screen.dart`, `product_detail_screen.dart`)
  - `widgets/` — Komponen UI yang dipakai ulang (`product_card.dart`)

## 3. Skema Database (Supabase PostgreSQL)
Tabel: `products`
| Kolom | Tipe | Keterangan |
| :--- | :--- | :--- |
| `id` | `BIGINT` (PK, Identity) | ID unik otomatis |
| `sku` | `TEXT` (UNIQUE, NOT NULL) | Kode barang (misal: `SKU-KB-001`) |
| `name` | `TEXT` (NOT NULL) | Nama barang |
| `category` | `TEXT` (NOT NULL) | Kategori barang |
| `price` | `NUMERIC` (DEFAULT 0) | Harga satuan (Rupiah) |
| `stock` | `INT` (DEFAULT 0) | Jumlah stok tersedia |
| `created_at` | `TIMESTAMPTZ` (DEFAULT NOW()) | Waktu dibuat |

## 4. Fitur & Alur Layar (Fase 1 - Core Inventory)
1. **Home Screen (Daftar Inventaris):**
   - Ringkasan singkat di atas (Total SKU & Total Stok).
   - Kolom pencarian (cari berdasarkan Nama atau SKU).
   - Daftar barang dalam bentuk *Card* + *Pull-to-Refresh*.
   - Tombol cepat **Barang Masuk (+)** dan **Barang Keluar (-)** langsung di kartu (stok tidak boleh minus di bawah 0).
   - Wajib menangani 4 state: **Loading**, **Success**, **Empty**, dan **Error** (dengan tombol coba lagi).
2. **Product Form Screen (Tambah & Edit Barang):**
   - Form input: SKU, Nama, Kategori, Harga, Stok Awal.
   - Validasi input (wajib diisi, harga & stok harus angka valid).
3. **Product Detail Screen:**
   - Menampilkan detail lengkap barang, tombol Edit, dan tombol Hapus (dengan dialog konfirmasi).

## 5. Rencana Pengembangan (Fase 2 - Setelah Core Berjalan)
- Autentikasi Login & Logout (`Supabase Auth`) + mengaktifkan *Row Level Security* (RLS).
- Tabel `stock_mutations` untuk mencatat riwayat log siapa yang melakukan Barang Masuk/Keluar.