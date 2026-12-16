-- 0009_drafts.sql
-- Draf transaksi pindah dari perangkat ke server.
--
-- Alasan: draf adalah satu-satunya data milik operator yang boleh dihapus
-- tanpa merusak jejak. Dengan disimpan di server, "Hapus draf" menjadi
-- DELETE yang nyata, bukan sekadar membersihkan variabel di memori, dan
-- draf tidak hilang saat app ditutup.
--
-- Draf hanya berisi pekerjaan yang belum disubmit. Tidak ada trigger yang
-- menyentuh stok, mutasi, transaksi, atau dokumen referensi, jadi draf tidak
-- bisa mengubah saldo.

create table if not exists public.transaction_drafts (
  document_number text not null
    references public.reference_documents (number) on delete cascade,
  operator_id uuid not null references public.profiles (id) on delete cascade,
  based_on_version integer not null,
  updated_at timestamptz not null default now(),
  primary key (document_number, operator_id)
);

create table if not exists public.transaction_draft_items (
  document_number text not null,
  operator_id uuid not null,
  item_code text not null references public.items (code),
  quantity integer not null default 0 check (quantity >= 0),
  marked_unavailable boolean not null default false,
  primary key (document_number, operator_id, item_code),
  foreign key (document_number, operator_id)
    references public.transaction_drafts (document_number, operator_id)
    on delete cascade
);

create index if not exists draft_items_operator_idx
  on public.transaction_draft_items (operator_id);

alter table public.transaction_drafts      enable row level security;
alter table public.transaction_draft_items enable row level security;

-- Draf bersifat pribadi: operator hanya melihat drafnya sendiri.
drop policy if exists drafts_read_own on public.transaction_drafts;
create policy drafts_read_own on public.transaction_drafts
  for select to authenticated using (operator_id = auth.uid());

drop policy if exists draft_items_read_own on public.transaction_draft_items;
create policy draft_items_read_own on public.transaction_draft_items
  for select to authenticated using (operator_id = auth.uid());

grant select on public.transaction_drafts to authenticated;
grant select on public.transaction_draft_items to authenticated;
revoke all on public.transaction_drafts from anon;
revoke all on public.transaction_draft_items from anon;

-- ------------------------------------------------------------------ simpan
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
begin
  if v_profile.id is null then raise exception 'NOT_SIGNED_IN'; end if;

  select * into v_doc from public.reference_documents
   where number = p_document_number;
  if v_doc.number is null or v_doc.warehouse_code <> v_profile.warehouse_code then
    raise exception 'NOT_FOUND';
  end if;
  if v_doc.status = 'SUBMITTED' then raise exception 'ALREADY_SUBMITTED'; end if;
  if v_doc.version <> p_based_on_version then raise exception 'DOCUMENT_CHANGED'; end if;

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

-- ------------------------------------------------------------------ hapus
-- Satu-satunya DELETE yang boleh dilakukan operator pada data transaksi.
-- Hanya menghapus draf miliknya sendiri; baris transaksi, mutasi stok, dan
-- audit tidak pernah disentuh.
create or replace function public.delete_draft(p_document_number text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_profile public.profiles := private.current_profile();
  v_deleted integer;
begin
  if v_profile.id is null then raise exception 'NOT_SIGNED_IN'; end if;

  delete from public.transaction_drafts
   where document_number = p_document_number and operator_id = v_profile.id;
  get diagnostics v_deleted = row_count;

  if v_deleted > 0 then
    insert into public.audit_events
      (actor_id, actor_nik, warehouse_code, action, entity, entity_id, summary)
    values (v_profile.id, v_profile.nik, v_profile.warehouse_code,
            'delete_draft', 'reference_document', p_document_number,
            'Menghapus draf ' || p_document_number);
  end if;
end $$;

revoke all on function public.save_draft(text, integer, jsonb) from public, anon;
revoke all on function public.delete_draft(text) from public, anon;

grant execute on function public.save_draft(text, integer, jsonb) to authenticated;
grant execute on function public.delete_draft(text) to authenticated;
