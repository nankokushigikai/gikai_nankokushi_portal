-- ----------------------------------------------------------------------
-- メモ・タグ・手書きの持ち主IDの引き継ぎ 03: 取り消し
--
-- 02 で書き換えた行だけを名簿IDに戻す。記録表は残す。
-- タグの「未ログインなら許可」条件は戻さない。
-- ----------------------------------------------------------------------
begin;

update public.document_notes n
set member_id = b.old_member_id
from portal_backup.note_owner_migration b
where b.table_name = 'document_notes' and b.row_id = n.id and n.member_id = b.new_member_id;

update public.document_ink_notes n
set member_id = b.old_member_id
from portal_backup.note_owner_migration b
where b.table_name = 'document_ink_notes' and b.row_id = n.id and n.member_id = b.new_member_id;

update public.document_tags n
set member_id = b.old_member_id
from portal_backup.note_owner_migration b
where b.table_name = 'document_tags' and b.row_id = n.id and n.member_id = b.new_member_id;

commit;
