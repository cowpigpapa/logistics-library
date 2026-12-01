-- 관리자 전용 보고서 데이터(/csat-radar 등): 페이지에는 그리는 코드만 두고, 숫자는 이 표에만 둔다.
-- 관리자 키(link_check_secret)가 맞을 때만 읽는다. 데이터 넣기는 SQL 편집기에서 직접 한다(저장소에 데이터를 커밋하지 않는다).
create table if not exists public.report_data (
  id text primary key check (id ~ '^[a-z0-9-]{1,40}$'),   -- 예: csat-2026
  title text not null default '',
  data jsonb not null,
  updated_at timestamptz not null default now()
);
alter table public.report_data enable row level security;
revoke all on public.report_data from anon, authenticated;

create or replace function public.get_report_data(p_secret text, p_id text)
returns jsonb language plpgsql stable security definer set search_path = public, extensions, pg_temp
as $$
begin
  if not public.link_check_secret_ok(p_secret) then raise exception 'not allowed'; end if;
  return (select data from public.report_data where id = p_id);
end;
$$;

revoke all on function public.get_report_data(text, text) from public;
grant execute on function public.get_report_data(text, text) to anon;
