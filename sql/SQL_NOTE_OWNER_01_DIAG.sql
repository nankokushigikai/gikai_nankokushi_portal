-- ----------------------------------------------------------------------
-- メモ・タグ・手書きの持ち主IDの引き継ぎ 01: 確認（読み取りのみ）
--
-- 名簿ID(member_directory.member_id)で保存された古い行は、権限ルール
-- (member_id = current_member_id() = ログインアカウントのID) に一致せず
-- 画面に表示されない。02 を実行すると何が起きるかを一覧にする。
-- メモの本文は出力しない。
-- ----------------------------------------------------------------------
with owner_map as (
    -- 名簿とログインアカウントがメールアドレスで1対1に対応するものだけ
    select m.member_id::text as old_id, u.id::text as new_id
    from public.member_directory m
    join auth.users u on lower(trim(u.email)) = lower(trim(m.email))
    where coalesce(trim(m.email), '') <> ''
      and (select count(*) from public.member_directory m2 where lower(trim(m2.email)) = lower(trim(m.email))) = 1
      and (select count(*) from auth.users u2 where lower(trim(u2.email)) = lower(trim(u.email))) = 1
)
select 'document_notes' as table_name, n.id, n.member_id as old_member_id, n.session_id, n.document_name,
       case
           when o.new_id is null then '対応するログインアカウントなし（そのまま残す）'
           when exists (select 1 from public.document_notes x
                        where x.member_id = o.new_id and x.session_id = n.session_id
                          and x.document_name = n.document_name and x.page_number = n.page_number)
               then '同じ場所に新しいデータあり（そのまま残す）'
           else '引き継ぐ'
       end as result
from public.document_notes n
left join owner_map o on o.old_id = n.member_id
where n.member_id in (select member_id::text from public.member_directory)
union all
select 'document_ink_notes', n.id, n.member_id, n.session_id, n.document_name,
       case
           when o.new_id is null then '対応するログインアカウントなし（そのまま残す）'
           when exists (select 1 from public.document_ink_notes x
                        where x.member_id = o.new_id and x.session_id = n.session_id
                          and x.document_name = n.document_name)
               then '同じ場所に新しいデータあり（そのまま残す）'
           else '引き継ぐ'
       end
from public.document_ink_notes n
left join owner_map o on o.old_id = n.member_id
where n.member_id in (select member_id::text from public.member_directory)
union all
select 'document_tags', n.id, n.member_id, n.session_id, n.document_name,
       case
           when o.new_id is null then '対応するログインアカウントなし（そのまま残す）'
           else '引き継ぐ'
       end
from public.document_tags n
left join owner_map o on o.old_id = n.member_id
where n.member_id in (select member_id::text from public.member_directory)
order by 1, 2;
