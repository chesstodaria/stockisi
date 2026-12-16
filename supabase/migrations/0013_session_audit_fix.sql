-- 0013_session_audit_fix.sql
-- Menyempurnakan audit sesi dari 0010.
--
-- 0010 mencoba menulis audit `login` dari Edge Function `login` memakai
-- service role. Di project ini percobaan itu gagal dengan
-- "permission denied for table audit_events": permintaan PostgREST berjalan
-- sebagai `authenticated`, bukan `service_role`. Menulis audit dari sisi
-- klien juga tidak bisa, karena `audit_events` hanya punya policy SELECT.
--
-- Karena itu pencatatan dipindah ke RPC yang sudah dipanggil alur login:
--   * `start_session`  -> action 'login'  (hanya kalau sesi benar-benar diberikan)
--   * `end_session`    -> action 'logout' (hanya kalau baris sesi memang dilepas)
--
-- Keduanya SECURITY DEFINER, jadi penulisan audit tetap terjadi di server dan
-- tidak bergantung pada hak tulis klien. JWT hanya bisa diperoleh setelah kata
-- sandi lolos di Edge Function, sehingga "ada sesi" setara dengan "login sah".
--
-- Perubahan pada `end_session`: audit hanya ditulis kalau ada baris yang
-- terhapus. Tanpa itu, menolak "Gunakan di sini" pada dialog akun-sedang-
-- dipakai akan meninggalkan baris "Keluar" tanpa pasangan "Masuk".

create or replace function public.start_session(
  p_device_id text,
  p_force boolean default false
)
returns table (granted boolean, other_device_id text)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_profile public.profiles := private.current_profile();
  v_row public.active_sessions;
begin
  if v_profile.id is null then raise exception 'NOT_SIGNED_IN'; end if;

  select * into v_row from public.active_sessions
   where profile_id = v_profile.id for update;

  if v_row.profile_id is not null
     and v_row.device_id <> p_device_id
     and not p_force then
    return query select false, v_row.device_id;
    return;
  end if;

  insert into public.active_sessions (profile_id, device_id)
  values (v_profile.id, p_device_id)
  on conflict (profile_id) do update
    set device_id = excluded.device_id, last_seen_at = now();

  if v_row.profile_id is not null and v_row.device_id <> p_device_id then
    insert into public.audit_events
      (actor_id, actor_nik, warehouse_code, action, entity, summary)
    values (v_profile.id, v_profile.nik, v_profile.warehouse_code,
            'force_session', 'session', 'Sesi dipindahkan ke perangkat lain');
  end if;

  insert into public.audit_events
    (actor_id, actor_nik, warehouse_code, action, entity, summary)
  values (v_profile.id, v_profile.nik, v_profile.warehouse_code,
          'login', 'session',
          'Masuk aplikasi dari ' || v_profile.warehouse_code);

  return query select true, null::text;
end $$;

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

  -- FOUND diisi DELETE: false kalau sesi sudah dipegang perangkat lain atau
  -- sudah tidak ada, dan dalam hal itu tidak ada yang perlu dicatat.
  if found then
    insert into public.audit_events
      (actor_id, actor_nik, warehouse_code, action, entity, summary)
    values (v_profile.id, v_profile.nik, v_profile.warehouse_code,
            'logout', 'session', 'Keluar aplikasi');
  end if;
end $$;

revoke all on function public.start_session(text, boolean) from public, anon;
revoke all on function public.end_session(text) from public, anon;

grant execute on function public.start_session(text, boolean) to authenticated;
grant execute on function public.end_session(text) to authenticated;
