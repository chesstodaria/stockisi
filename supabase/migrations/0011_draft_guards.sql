-- 0011_draft_guards.sql
-- Dua penjagaan yang muncul setelah draf dan arsip dipindah ke server.
--
-- 1. Dokumen yang diarsipkan tidak boleh berubah status menjadi SUBMITTED.
--    Tanpa ini, dokumen arsip masih bisa disubmit lewat panggilan API
--    langsung, padahal di layar dokumen itu sudah keluar dari daftar kerja.
--    Ditegakkan sebagai trigger supaya berlaku untuk semua jalur, bukan
--    hanya jalur yang kebetulan diperiksa hari ini.
--
-- 2. `save_draft` hanya menerima barang yang memang ada di dokumen itu.
--    Sebelumnya kode barang apa pun diterima selama ada di tabel `items`,
--    sehingga draf bisa berisi baris asing yang tidak pernah muncul di layar.

create or replace function private.guard_archived_document()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if old.archived_at is not null
     and new.status = 'SUBMITTED'
     and new.status <> old.status then
    raise exception 'DOCUMENT_ARCHIVED';
  end if;
  return new;
end $$;

drop trigger if exists reference_documents_guard_archived
  on public.reference_documents;
create trigger reference_documents_guard_archived
  before update on public.reference_documents
  for each row execute function private.guard_archived_document();

create or replace function public.save_draft(
  p_document_number text,
  p_based_on_version integer,
  p_lines jsonb
) returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_profile public.profiles := private.current_profile();
  v_doc public.reference_documents;
  v_line jsonb;
  v_item_code text;
  v_quantity integer;
begin
  if v_profile.id is null then raise exception 'NOT_SIGNED_IN'; end if;

  select * into v_doc from public.reference_documents
   where number = p_document_number;
  if v_doc.number is null
     or v_doc.warehouse_code <> v_profile.warehouse_code
     or v_doc.archived_at is not null then
    raise exception 'NOT_FOUND';
  end if;
  if v_doc.status = 'SUBMITTED' then raise exception 'ALREADY_SUBMITTED'; end if;
  if v_doc.version <> p_based_on_version then raise exception 'DOCUMENT_CHANGED'; end if;

  -- Validasi seluruh baris sebelum ada yang ditulis.
  for v_line in
    select * from jsonb_array_elements(coalesce(p_lines, '[]'::jsonb))
  loop
    v_item_code := v_line->>'item_code';
    v_quantity := coalesce((v_line->>'quantity')::integer, 0);
    if v_quantity < 0 then
      raise exception 'RULES_NOT_MET: kuantitas tidak boleh negatif';
    end if;
    if not exists (
      select 1 from public.reference_document_items
       where document_number = p_document_number and item_code = v_item_code
    ) then
      raise exception 'RULES_NOT_MET: barang bukan bagian dokumen ini';
    end if;
  end loop;

  insert into public.transaction_drafts
    (document_number, operator_id, based_on_version, updated_at)
  values (p_document_number, v_profile.id, p_based_on_version, now())
  on conflict (document_number, operator_id) do update
    set based_on_version = excluded.based_on_version,
        updated_at = now();

  delete from public.transaction_draft_items
   where document_number = p_document_number and operator_id = v_profile.id;

  for v_line in
    select * from jsonb_array_elements(coalesce(p_lines, '[]'::jsonb))
  loop
    insert into public.transaction_draft_items
      (document_number, operator_id, item_code, quantity, marked_unavailable)
    values (
      p_document_number,
      v_profile.id,
      v_line->>'item_code',
      coalesce((v_line->>'quantity')::integer, 0),
      coalesce((v_line->>'marked_unavailable')::boolean, false)
    );
  end loop;
end $$;

revoke all on function public.save_draft(text, integer, jsonb) from public, anon;
grant execute on function public.save_draft(text, integer, jsonb) to authenticated;
