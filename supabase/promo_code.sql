-- 프로모션 코드함(/promo-codes): 운영자 개인용. Microsoft Store 프로모션 코드의 사용 여부·메모를 표시한다.
-- 관리자 키(link_check_secret)로만 읽고 쓴다. 코드 값은 이 표에만 두고 저장소·페이지에는 넣지 않는다.
create table if not exists public.promo_code (
  code text primary key check (code ~ '^[A-Z0-9]{5}(-[A-Z0-9]{5}){4}$'),
  code_id text not null default '',      -- 파트너 센터 Code ID
  product text not null default '',      -- Product name (예: remove_ads)
  order_name text not null default '',   -- Order name
  start_date date,
  used boolean not null default false,
  memo text not null default '',         -- 누구 것인지
  used_at date,                          -- 사용으로 체크한 날(서울 기준)
  created_at timestamptz not null default now(),
  updated_at timestamptz
);
-- 2026-11-30: 온하루 자체 광고 제거 코드(ONHARU-XXXX-XXXX-XXXX-XXXX)도 받는다. 이미 만든 표에는 아래 두 줄만 실행하면 된다.
alter table public.promo_code drop constraint if exists promo_code_code_check;
alter table public.promo_code add constraint promo_code_code_check
  check (code ~ '^([A-Z0-9]{5}(-[A-Z0-9]{5}){4}|(ONHARU|JANGJJAGI)-[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4})$');
-- 2026-12-22: 장짜기 Pro 코드(JANGJJAGI-XXXX-XXXX-XXXX-XXXX)도 받는다. 위 두 줄(drop · add constraint)을 다시 실행하면 된다.
alter table public.promo_code enable row level security;
revoke all on public.promo_code from anon, authenticated;

create or replace function public.get_promo_codes(p_secret text)
returns setof public.promo_code language plpgsql stable security definer set search_path = public, extensions, pg_temp
as $$
begin
  if not public.link_check_secret_ok(p_secret) then raise exception 'not allowed'; end if;
  return query select * from public.promo_code order by created_at, code_id, code;
end;
$$;

create or replace function public.save_promo_code(p_secret text, p_code text, p_used boolean, p_memo text)
returns public.promo_code language plpgsql security definer set search_path = public, extensions, pg_temp
as $$
declare r public.promo_code;
begin
  if not public.link_check_secret_ok(p_secret) then raise exception 'not allowed'; end if;
  update public.promo_code
     set used_at = case when coalesce(p_used, false) and not used then (now() at time zone 'Asia/Seoul')::date
                        when coalesce(p_used, false) then used_at else null end,
         used = coalesce(p_used, false),
         memo = left(coalesce(p_memo, ''), 60),
         updated_at = now()
   where code = p_code
  returning * into r;
  if not found then raise exception 'unknown code'; end if;
  return r;
end;
$$;

-- p_rows: [{code, code_id, product, order_name, start_date('YYYY-MM-DD' 또는 ''), used, memo}] — 이미 있는 코드는 건너뛴다.
create or replace function public.add_promo_codes(p_secret text, p_rows jsonb)
returns integer language plpgsql security definer set search_path = public, extensions, pg_temp
as $$
declare n integer;
begin
  if not public.link_check_secret_ok(p_secret) then raise exception 'not allowed'; end if;
  if jsonb_typeof(p_rows) <> 'array' or jsonb_array_length(p_rows) > 500 then raise exception 'bad rows'; end if;
  insert into public.promo_code (code, code_id, product, order_name, start_date, used, memo, used_at)
  select upper(x->>'code'), left(coalesce(x->>'code_id', ''), 40), left(coalesce(x->>'product', ''), 80),
         left(coalesce(x->>'order_name', ''), 80), nullif(x->>'start_date', '')::date,
         coalesce((x->>'used')::boolean, false), left(coalesce(x->>'memo', ''), 60),
         case when coalesce((x->>'used')::boolean, false) then (now() at time zone 'Asia/Seoul')::date end
    from jsonb_array_elements(p_rows) x
  on conflict (code) do nothing;
  get diagnostics n = row_count;
  return n;
end;
$$;

create or replace function public.delete_promo_code(p_secret text, p_code text)
returns void language plpgsql security definer set search_path = public, extensions, pg_temp
as $$
begin
  if not public.link_check_secret_ok(p_secret) then raise exception 'not allowed'; end if;
  delete from public.promo_code where code = p_code;
end;
$$;

revoke all on function public.get_promo_codes(text) from public;
revoke all on function public.save_promo_code(text, text, boolean, text) from public;
revoke all on function public.add_promo_codes(text, jsonb) from public;
revoke all on function public.delete_promo_code(text, text) from public;
grant execute on function public.get_promo_codes(text) to anon;
grant execute on function public.save_promo_code(text, text, boolean, text) to anon;
grant execute on function public.add_promo_codes(text, jsonb) to anon;
grant execute on function public.delete_promo_code(text, text) to anon;
