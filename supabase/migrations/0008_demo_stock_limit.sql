-- 0008_demo_stock_limit.sql
-- Satu dokumen tambahan untuk mendemokan batas stok INT di Supabase.
--
-- Gas argon (BRG-0007) diminta 30 TBG, sedangkan saldo saat ini 24 TBG.
-- Input di atas 24 ditolak, baik di layar ("Maksimal 24 TBG") maupun di RPC.
-- Tidak ada transaksi historis yang menyertakan dokumen ini, jadi saldo tetap
-- konsisten.

insert into public.reference_documents
  (number, type, warehouse_code, counterparty, document_date, status, version)
values
  ('BON-2611-0018','INT','WH01','Lini Produksi 2 - Pengecatan','2026-11-22','OPEN',0)
on conflict (number) do nothing;

insert into public.reference_document_items
  (document_number, item_code, ordered_quantity, processed_quantity, status)
values
  ('BON-2611-0018','BRG-0007',30,0,'PENDING')
on conflict (document_number, item_code) do nothing;
