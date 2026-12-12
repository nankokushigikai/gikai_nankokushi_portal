-- ----------------------------------------------------------------------
-- メモ・タグ・手書きの持ち主IDの引き継ぎ 02: 実行
--
-- ・名簿IDの行を、ログインアカウントのIDに書き換える（行の削除はしない）
-- ・書き換えた行は portal_backup.note_owner_migration に記録する（03 で元に戻せる）
-- ・document_tags の「未ログインなら許可」条件を削除する
-- 事前に 01 で対象を確認すること。全体が1つのトランザクションで実行される。
-- ----------------------------------------------------------------------
begin;

-- 記録表。APIに公開されないスキーマに置き、RLSでも一般利用者を締め出す
create schema if not exists portal_backup;
revoke all on schema portal_backup from public, anon, authenticated;

create table if not exists portal_backup.note_owner_migration (
    table_name text not null,
    row_id bigint not null,
    old_member_id text not null,
    new_member_id text not null,
    migrated_at timestamptz not null default now(),
    primary key (table_name, row_id)
);
alter table portal_backup.note_owner_migration enable row level security;
revoke all on portal_backup.note_owner_migration from public, anon, authenticated;
drop policy if exists note_owner_migration_deny_all on portal_backup.note_owner_migration;
create policy note_owner_migration_deny_all on portal_backup.note_owner_migration
as restrictive for all to anon, authenticated
using (false) with check (false);

-- 一時テーブルは使わない（SQL Editorでは、後から参照できずエラーになることがある）

-- テキストメモ
insert into portal_backup.note_owner_migration (table_name, row_id, old_member_id, new_member_id)
with owner_map as (
    select m.member_id::text as old_id, u.id::text as new_id
    from public.member_directory m
    join auth.users u on lower(trim(u.email)) = lower(trim(m.email))
    where coalesce(trim(m.email), '') <> ''
      and (select count(*) from public.member_directory m2 where lower(trim(m2.email)) = lower(trim(m.email))) = 1
      and (select count(*) from auth.users u2 where lower(trim(u2.email)) = lower(trim(u.email))) = 1
)
select 'document_notes', n.id, n.member_id, o.new_id
from public.document_notes n
join owner_map o on o.old_id = n.member_id
where not exists (select 1 from public.document_notes x
                  where x.member_id = o.new_id and x.session_id = n.session_id
                    and x.document_name = n.document_name and x.page_number = n.page_number)
on conflict (table_name, row_id) do nothing;

update public.document_notes n
set member_id = b.new_member_id
from portal_backup.note_owner_migration b
where b.table_name = 'document_notes' and b.row_id = n.id and n.member_id = b.old_member_id;

-- 手書きメモ
insert into portal_backup.note_owner_migration (table_name, row_id, old_member_id, new_member_id)
with owner_map as (
    select m.member_id::text as old_id, u.id::text as new_id
    from public.member_directory m
    join auth.users u on lower(trim(u.email)) = lower(trim(m.email))
    where coalesce(trim(m.email), '') <> ''
      and (select count(*) from public.member_directory m2 where lower(trim(m2.email)) = lower(trim(m.email))) = 1
      and (select count(*) from auth.users u2 where lower(trim(u2.email)) = lower(trim(u.email))) = 1
)
select 'document_ink_notes', n.id, n.member_id, o.new_id
from public.document_ink_notes n
join owner_map o on o.old_id = n.member_id
where not exists (select 1 from public.document_ink_notes x
                  where x.member_id = o.new_id and x.session_id = n.session_id
                    and x.document_name = n.document_name)
on conflict (table_name, row_id) do nothing;

update public.document_ink_notes n
set member_id = b.new_member_id
from portal_backup.note_owner_migration b
where b.table_name = 'document_ink_notes' and b.row_id = n.id and n.member_id = b.old_member_id;

-- タグ
insert into portal_backup.note_owner_migration (table_name, row_id, old_member_id, new_member_id)
with owner_map as (
    select m.member_id::text as old_id, u.id::text as new_id
    from public.member_directory m
    join auth.users u on lower(trim(u.email)) = lower(trim(m.email))
    where coalesce(trim(m.email), '') <> ''
      and (select count(*) from public.member_directory m2 where lower(trim(m2.email)) = lower(trim(m.email))) = 1
      and (select count(*) from auth.users u2 where lower(trim(u2.email)) = lower(trim(u.email))) = 1
)
select 'document_tags', n.id, n.member_id, o.new_id
from public.document_tags n
join owner_map o on o.old_id = n.member_id
on conflict (table_name, row_id) do nothing;

update public.document_tags n
set member_id = b.new_member_id
from portal_backup.note_owner_migration b
where b.table_name = 'document_tags' and b.row_id = n.id and n.member_id = b.old_member_id;

-- タグの権限ルール: 本人の行だけにする
drop policy if exists document_tags_select_own on public.document_tags;
create policy document_tags_select_own on public.document_tags
for select using (member_id = public.current_member_id());

drop policy if exists document_tags_insert_own on public.document_tags;
create policy document_tags_insert_own on public.document_tags
for insert with check (member_id = public.current_member_id());

drop policy if exists document_tags_update_own on public.document_tags;
create policy document_tags_update_own on public.document_tags
for update using (member_id = public.current_member_id())
with check (member_id = public.current_member_id());

drop policy if exists document_tags_delete_own on public.document_tags;
create policy document_tags_delete_own on public.document_tags
for delete using (member_id = public.current_member_id());

commit;

-- 結果（表ごとの引き継ぎ件数）
select table_name, count(*) as migrated
from portal_backup.note_owner_migration
group by table_name
order by table_name;
