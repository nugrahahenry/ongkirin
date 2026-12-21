# Backend tests (lokal, tanpa akses Supabase/Midtrans)

```powershell
cd supabase/tests
npm install
npm test
```

- `db.mjs`: Postgres lokal (PGlite) + stub Supabase (`auth.users`, `auth.uid()`,
  role `anon`/`authenticated`/`service_role`). Menjalankan semua file di
  `supabase/migrations` berurutan.
- `edge/`: menjalankan `supabase/functions/*/index.ts` asli di Node
  (`--experimental-strip-types`). `Deno` dan `@supabase/supabase-js` diganti
  versi tiruan yang menembak ke PGlite sebagai `service_role`. RajaOngkir dan
  Midtrans diganti fake dengan format respons asli.
- `fixtures/`: respons asli RajaOngkir yang direkam (tanpa data rahasia).
- `admin_products_*.test.mjs`: CRUD Barang (SQL + HTTP).
- `auth_profile.test.mjs`: registrasi (trigger profil, sanitasi metadata, role
  selalu user), validasi update profil, batas akses, backfill profil.
- `checkout_e2e.test.mjs`: registrasi → cek ongkir → quote → checkout →
  Snap → webhook/refresh → riwayat + invoice, termasuk expire, deny→settlement,
  batas waktu bayar (order ditinggal + sweeper), metode bayar, dan dokumen invoice
  (`get_my_invoice_v2`), serta riwayat pembelian: timeline status, admin kirim
  dengan resi (`admin-orders`), konfirmasi diterima, dan selesai otomatis.

Yang tidak tercakup: Supabase Auth (GoTrue) asli, RLS/grant di project remote,
dan Midtrans asli. Itu diuji oleh skrip `supabase/verification/*_smoke.ps1` (`auth_smoke.ps1` untuk login/refresh/logout)
yang dijalankan owner.
