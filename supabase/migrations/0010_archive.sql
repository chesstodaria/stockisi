-- 0010_archive.sql
-- Soft delete dokumen referensi.
--
-- Dokumen yang tidak relevan lagi (misalnya dibatalkan vendor, atau salah
-- kirim ke gudang) bisa dikeluarkan dari daftar kerja tanpa menghapus
-- barisnya. Stok, transaksi, dan audit tetap utuh, dan dokumen bisa
-- dipulihkan.
--
-- Batas yang ditegakkan di server:
--   * hanya dokumen gudang operator sendiri
--   * hanya dokumen berstatus OPEN; dokumen SUBMITTED sudah menjadi riwayat
--   * tidak boleh saat dokumen sedang dipegang operator lain
-- Dokumen yang sudah punya transaksi tetap boleh diarsipkan hanya kalau
-- masih OPEN; transaksinya tidak ikut berubah.

alter table public.reference_documents
  add column if not exists archived_at timestamptz,
  add column if not exists archived_by uuid references public.profiles (id);

create index if not exists docs_archived_idx
  on public.reference_documents (warehouse_code, type, archived_at);

create or replace function public.archive_document(p_document_number text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_profile public.profiles := private.current_profile();
  v_doc public.reference_documents;
  v_claim public.document_claims;
begin
  if v_profile.id is null then raise exception 'NOT_SIGNED_IN'; end if;

  select * into v_doc from public.reference_documents
   where number = p_document_number for update;
  if v_doc.number is null or v_doc.warehouse_code <> v_profile.warehouse_code then
    raise exception 'NOT_FOUND';
  end if;
  if v_doc.status = 'SUBMITTED' then raise exception 'ALREADY_SUBMITTED'; end if;
  if v_doc.archived_at is not null then raise exception 'ALREADY_ARCHIVED'; end if;

  select * into v_claim from public.document_claims
   where document_number = p_document_number;
  if v_claim.document_number is not null
     and v_claim.expires_at > now()
     and v_claim.claimed_by <> v_profile.id then
    raise exception 'DOCUMENT_CLAIMED';
  end if;

  update public.reference_documents
     set archived_at = now(), archived_by = v_profile.id
   where number = p_document_number;

  insert into public.audit_events
    (actor_id, actor_nik, warehouse_code, action, entity, entity_id, summary)
  values (v_profile.id, v_profile.nik, v_profile.warehouse_code,
          'archive', 'reference_document', p_document_number,
          'Mengarsipkan ' || p_document_number);
end $$;

create or replace function public.restore_document(p_document_number text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_profile public.profiles := private.current_profile();
  v_doc public.reference_documents;
begin
  if v_profile.id is null then raise exception 'NOT_SIGNED_IN'; end if;

  select * into v_doc from public.reference_documents
   where number = p_document_number for update;
  if v_doc.number is null or v_doc.warehouse_code <> v_profile.warehouse_code then
    raise exception 'NOT_FOUND';
  end if;
  if v_doc.archived_at is null then raise exception 'NOT_ARCHIVED'; end if;

  update public.reference_documents
     set archived_at = null, archived_by = null
   where number = p_document_number;

  insert into public.audit_events
    (actor_id, actor_nik, warehouse_code, action, entity, entity_id, summary)
  values (v_profile.id, v_profile.nik, v_profile.warehouse_code,
          'restore', 'reference_document', p_document_number,
          'Memulihkan ' || p_document_number);
end $$;

revoke all on function public.archive_document(text) from public, anon;
revoke all on function public.restore_document(text) from public, anon;

grant execute on function public.archive_document(text) to authenticated;
grant execute on function public.restore_document(text) to authenticated;
