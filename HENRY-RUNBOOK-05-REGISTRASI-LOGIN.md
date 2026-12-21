# Runbook 05 — Registrasi & Login

Untuk: Henry (pemilik akses Supabase)
Dari: Hann (backend)
Prasyarat: tidak ada. Runbook ini bisa dijalankan sebelum atau sesudah runbook 01–04.

Aturan tetap sama: jangan tempel key, token, password, atau data user ke chat atau file. Jangan pakai `supabase db push`.

---

## 1. Ringkasan dari Hann

### Yang sudah aman sejak E2 (tidak diubah)
- Registrasi dan login memakai Supabase Auth langsung (`/auth/v1/signup`, `/auth/v1/token`). Password tidak pernah melewati kode kita.
- Setiap akun baru otomatis mendapat profil dengan **role `user`**. Field `role` di metadata signup diabaikan.
- Client hanya boleh membaca profilnya sendiri dan hanya boleh mengubah `full_name` dan `phone`. Kolom `role` tidak bisa diubah dari aplikasi.
- `is_admin()` mensyaratkan role `admin` **dan** email terkonfirmasi.

### Celah yang ditemukan
1. **`full_name` dan `phone` tidak divalidasi server.** Lewat API langsung, siapa pun bisa menyimpan nama 1 MB, karakter kontrol, atau "abc" sebagai nomor HP. Ini berlaku saat signup (metadata) maupun saat `PATCH /rest/v1/profiles`.
2. **Metadata signup yang aneh tidak boleh menggagalkan registrasi.** Kalau trigger error, Supabase hanya menjawab "Database error saving new user".
3. **Akun lama tanpa profil.** User yang dibuat sebelum trigger ada tidak punya baris `profiles`, sehingga setelah login aplikasi menampilkan "Profil user tidak ditemukan".
4. **Login Google tidak mengisi nama.** Google menyimpan nama di metadata `name`, bukan `full_name`, jadi profil terisi kosong.

### Perbaikan: `supabase/migrations/20261222002700_auth_profile_hardening.sql`
- Trigger `profiles_normalize`: nama di-trim, spasi ganda diringkas, dan karakter kontrol dibuang. Nomor HP dibersihkan dari spasi, `-`, `.`, dan `( )`. Nama kosong ditolak saat update (`PROFILE_NAME_REQUIRED`).
- Constraint `profiles_full_name_length` (maksimal 100 karakter) dan `profiles_phone_format` (`+` opsional diikuti 8–15 digit). Keduanya dipasang `NOT VALID`: semua penulisan baru dicek, tapi baris lama tidak diubah.
- `handle_new_user` versi baru: tetap selalu `role user`, mengambil nama dari `full_name` atau `name` (Google), nama dipotong 100 karakter, dan nomor HP tidak valid dibuang. Signup tidak pernah gagal karena data profil.
- Backfill profil (`role user`) untuk akun `auth.users` yang belum punya profil.

### Hasil uji lokal
`cd supabase/tests && npm install && npm test` → **44/44 pass**. Enam tes baru di `auth_profile.test.mjs`:

| Tes | Skenario | Hasil |
|---|---|---|
| REGISTER | Akun baru mendapat `role user` walau metadata berisi `role: admin`; nomor `0812-3456-7890` disimpan `081234567890` | pass |
| REGISTER | Nama 300 karakter + karakter kontrol dipotong jadi 100, HP "abc" dibuang, nama Google (`name`) dipakai, metadata kosong tetap berhasil, `+62 (812) …` dinormalisasi | pass |
| PROFILE | Pemilik bisa update (dinormalisasi). Nama lebih dari 100, HP tidak valid atau terlalu pendek, dan nama kosong ditolak. HP kosong menghapus nomor | pass |
| PROFILE | Ubah role ditolak, profil orang lain tidak bisa diubah atau dilihat, insert/delete ditolak, anon tidak bisa membaca | pass |
| ADMIN | `is_admin()` false untuk admin yang emailnya belum terkonfirmasi | pass |
| BACKFILL | Akun tanpa profil mendapat profil `role user`; migration aman dijalankan ulang | pass |

Login, refresh token, dan logout ke Supabase Auth asli tidak bisa diuji lokal. Itu dicek oleh `supabase/verification/auth_smoke.ps1` (Langkah 5).

---

## 2. Langkah eksekusi (Henry)

### Langkah 1 — Cek kondisi remote (read-only)
```sql
select count(*) as users_without_profile
from auth.users u where not exists (select 1 from public.profiles p where p.id = u.id);

select count(*) filter (where char_length(full_name) > 100) as names_too_long,
       count(*) filter (where phone is not null
         and regexp_replace(phone, '[\s().-]', '', 'g') !~ '^\+?[0-9]{8,15}$') as phones_invalid,
       count(*) filter (where role = 'admin') as admins
from public.profiles;

select exists (select 1 from pg_trigger where tgname = 'on_auth_user_created') as signup_trigger;  -- true
```
Catat hasilnya. Baris lama yang melanggar aturan baru tidak diubah oleh migration, tetapi update berikutnya pada baris itu akan memintanya diperbaiki.

### Langkah 2 — Pengaturan Auth di Dashboard (cek dulu, ubah hanya dengan persetujuanmu)
Dashboard → **Authentication**:
1. **Sign In / Providers → Email**: pastikan Email provider aktif.
   - **Confirm email**: disarankan **ON**. Admin (`is_admin()`) wajib email terkonfirmasi. Flutter sudah menangani signup tanpa sesi dengan pesan "Periksa email untuk verifikasi akun".
   - **Minimum password length**: disarankan **8**. Flutter `updatePassword` saat ini mengecek minimal 6; Henry bisa menaikkannya ke 8 supaya sama.
2. **URL Configuration**:
   - **Site URL** = origin aplikasi (sama dengan secret `ONGKIRIN_APP_ORIGIN`, misalnya `http://localhost:51987` untuk Flutter Web dev).
   - **Redirect URLs**: tambahkan nilai `authRedirectUrl` yang dipakai Flutter (`SupabaseConfig.configuredAuthRedirect`, dari `--dart-define`). URL ini dipakai link konfirmasi email, reset password, dan login Google. URL yang tidak terdaftar akan ditolak atau dialihkan ke Site URL.
3. **Rate Limits**: biarkan default. Catatan: SMTP bawaan Supabase hanya mengizinkan sedikit email per jam. Untuk demo cukup; untuk banyak tester, pasang SMTP sendiri.
4. (Opsional) **Google provider**: hanya kalau login Google ingin dipakai. Butuh Client ID dan Secret dari Google Cloud Console; isi hanya di Dashboard.

### Langkah 3 — Terapkan migration 027 (perlu persetujuanmu)
Salin seluruh isi `supabase/migrations/20261222002700_auth_profile_hardening.sql` ke SQL Editor, jalankan, lalu:
```sql
notify pgrst, 'reload schema';
```
Migration ini aman dijalankan ulang.

### Langkah 4 — Verifikasi (read-only)
```sql
select tgname from pg_trigger where tgname in ('profiles_normalize','on_auth_user_created');   -- 2 baris
select conname, convalidated from pg_constraint
where conname in ('profiles_full_name_length','profiles_phone_format');                       -- 2 baris, convalidated=false
select count(*) as users_without_profile
from auth.users u where not exists (select 1 from public.profiles p where p.id = u.id);        -- 0
```

### Langkah 5 — Smoke test Auth remote
```powershell
powershell -ExecutionPolicy Bypass -File supabase\verification\auth_smoke.ps1
```
Masukkan publishable key, email, dan password **akun demo buyer** (input password tersembunyi). Cek yang dijalankan:

| Cek | Isi |
|---|---|
| 1 | Password salah ditolak (400) |
| 2 | Login → access + refresh token, plus INFO apakah email terkonfirmasi |
| 3 | `GET /auth/v1/user` |
| 4–5 | Profil ada dengan role `user`; hanya profil sendiri yang terlihat |
| 6 | Mengubah role sendiri ditolak, role tetap `user` |
| 7a–7d | Nama dinormalisasi, HP tidak valid ditolak, nama kosong ditolak, nama asli dipulihkan |
| 8 | Refresh token menghasilkan access token baru |
| 9a–9b | Logout berhasil; refresh token setelah logout ditolak |
| 10 (opsional) | Registrasi akun baru dengan email milikmu sendiri (misalnya `nama+ongkirin1@gmail.com`) |

Untuk cek 10:
- Kalau Confirm email OFF, skrip langsung mengecek profil baru: role `user`, nama "Uji Registrasi", HP `081200001111`.
- Kalau ON, skrip mencatat "Confirm email: ON". Klik link di email, lalu login di aplikasi.
- Akun uji bisa dihapus di Dashboard → Authentication → Users.

Cek 7 mengubah nama akun demo sebentar lalu memulihkannya. Kalau nama aslinya kosong, nama dibiarkan "Smoke Test".

---

## 3. Yang dikirim ke Hann
Kirim teks saja, tanpa key, token, email, atau data pribadi:
1. Hasil Langkah 1 (angka-angka saja).
2. Status pengaturan Langkah 2: Confirm email ON/OFF, minimum password, apakah Site URL dan Redirect URLs sudah diisi (ya/tidak, tanpa menyalin URL kalau tidak mau), dan Google aktif atau tidak.
3. Hasil Langkah 4.
4. Semua baris PASS/FAIL/INFO dari `auth_smoke.ps1`.

---

## 4. Catatan untuk frontend (Henry)
- **Pesan error yang ramah.** PostgREST mengembalikan 400 dengan `message` mentah. Sarankan pemetaan di `updateProfile`:
  - pesan memuat `profiles_phone_format` → "Nomor HP harus 8–15 digit (boleh diawali +)."
  - `profiles_full_name_length` → "Nama maksimal 100 karakter."
  - `PROFILE_NAME_REQUIRED` → "Nama lengkap belum diisi."
- **Validasi di form, sama dengan server**: nama 1–100 karakter. HP opsional; setelah spasi, `-`, `.`, dan `( )` dibuang, harus cocok dengan `^\+?[0-9]{8,15}$`. Password minimal 8 kalau Langkah 2 diterapkan.
- **Registrasi**: kirim `data: {"full_name": ..., "phone": ...}` saat signup kalau ingin langsung mengisi HP. Field lain seperti `role` diabaikan server.
- **Login Google**: nama otomatis terisi dari akun Google setelah migration 027.
- **Error login dari GoTrue** (`error_code`):
  - `invalid_credentials` → "Email atau password salah."
  - `email_not_confirmed` → "Email belum diverifikasi. Cek inbox."
  - `over_request_rate_limit` / `over_email_send_rate_limit` → "Terlalu banyak percobaan, coba lagi nanti."
- **Sesi**: Flutter sudah menyimpan refresh token dan memanggil `grant_type=refresh_token`. Cek 8–9 di smoke test memastikan perilaku server sesuai.

---

## 5. Prompt siap tempel (untuk asisten AI Henry)
```
Kamu membantu saya (Henry) menjalankan Runbook 05 Ongkirin di Supabase project ayqkjvvlsyblpekmencd.
Baca HENRY-RUNBOOK-05-REGISTRASI-LOGIN.md dan supabase/migrations/20261222002700_auth_profile_hardening.sql.
Aturan:
- Jangan pernah meminta, menampilkan, atau menyimpan key, token, password, email, atau data user.
- Langkah 1 dan 4 read-only. Langkah 2 (mengubah pengaturan Auth) dan 3 (migration) mengubah remote:
  jelaskan dulu dampaknya dan tunggu persetujuan saya.
- Jangan gunakan `supabase db push`.
- Kalau ada cek yang FAIL, berhenti, jelaskan error-nya, dan siapkan ringkasan untuk Hann sesuai bagian "Yang dikirim ke Hann".
Lalu bantu saya memperbarui form registrasi/profil Flutter sesuai bagian 4 runbook (validasi dan pesan error).
```
