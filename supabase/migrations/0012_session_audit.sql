-- 0012_session_audit.sql
-- Audit untuk login dan logout.
--
-- Sebelumnya dua aksi ini hanya tercatat di implementasi tiruan, sehingga
-- layar Aktivitas di mode Supabase kehilangan baris "Masuk" dan "Keluar".
-- Login ditulis oleh Edge Function `login` (memakai service role, karena
-- pada saat itu klien belum memegang sesi). Logout ditulis di sini karena
-- pemanggilnya sudah membawa JWT.
--
-- `end_session` hanya menghapus baris sesi milik perangkat pemanggil. Kalau
-- sesi sudah dipindahkan ke perangkat lain, baris itu tidak tersentuh:
-- perangkat lama tidak boleh bisa mengeluarkan perangkat yang sedang aktif.
-- Baris audit tetap ditulis walaupun baris sesinya sudah tidak ada, karena
-- operator memang menekan Logout di perangkat itu.

create or replace function public.end_session(p_device_id text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_profile public.profiles := private.current_profile();
begin
  if v_profile.id is null then raise exception 'NOT_SIGNED_IN'; end if;

  delete from public.active_sessions
   where profile_id = v_profile.id
     and device_id = p_device_id;

  insert into public.audit_events
    (actor_id, actor_nik, warehouse_code, action, entity, summary)
  values (v_profile.id, v_profile.nik, v_profile.warehouse_code,
          'logout', 'session', 'Keluar aplikasi');
end $$;

revoke all on function public.end_session(text) from public, anon;

grant execute on function public.end_session(text) to authenticated;
