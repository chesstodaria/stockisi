-- 0007_profiles_read_warehouse.sql
-- Operator boleh membaca profil rekan satu gudang. Tanpa policy ini, join
-- `profiles` pada riwayat transaksi, kartu stok, dan klaim dokumen hanya
-- mengembalikan baris milik sendiri; transaksi operator lain tampil tanpa
-- nama dan NIK pemroses.
--
-- Yang terbuka hanya nama, NIK, dan gudang rekan sedudukan; profil gudang
-- lain tetap tertutup.

drop policy if exists profiles_read_warehouse on public.profiles;

create policy profiles_read_warehouse on public.profiles
  for select to authenticated
  using (warehouse_code = private.current_warehouse());
