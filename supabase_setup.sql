-- Hot Dog Shop Bar Olympics V3 — Supabase setup
-- Run this once in Supabase SQL Editor.

create extension if not exists pgcrypto;

create table if not exists public.bar_olympics_tournaments (
  code text primary key,
  admin_key text not null,
  payload jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

create table if not exists public.bar_olympics_submissions (
  id uuid primary key default gen_random_uuid(),
  tournament_code text not null references public.bar_olympics_tournaments(code) on delete cascade,
  task_id text not null,
  score_a numeric not null,
  score_b numeric not null,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  created_at timestamptz not null default now(),
  reviewed_at timestamptz
);

alter table public.bar_olympics_tournaments enable row level security;
alter table public.bar_olympics_submissions enable row level security;

-- No direct table access is needed by the browser. All access goes through the RPC functions below.
revoke all on public.bar_olympics_tournaments from anon, authenticated;
revoke all on public.bar_olympics_submissions from anon, authenticated;

create or replace function public.get_tournament_state(p_code text)
returns table(payload jsonb, updated_at timestamptz)
language sql
security definer
set search_path = public
as $$
  select t.payload, t.updated_at
  from public.bar_olympics_tournaments t
  where t.code = upper(trim(p_code));
$$;

create or replace function public.save_tournament_state(p_code text, p_admin_key text, p_payload jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_code text := upper(trim(p_code));
  v_existing text;
begin
  if v_code = '' or length(p_admin_key) < 12 then
    raise exception 'Invalid tournament code or organizer secret';
  end if;

  select admin_key into v_existing
  from public.bar_olympics_tournaments
  where code = v_code;

  if v_existing is null then
    insert into public.bar_olympics_tournaments(code, admin_key, payload)
    values (v_code, p_admin_key, p_payload);
  elsif v_existing <> p_admin_key then
    raise exception 'Organizer secret does not match';
  else
    update public.bar_olympics_tournaments
    set payload = p_payload, updated_at = now()
    where code = v_code;
  end if;

  return jsonb_build_object('ok', true, 'code', v_code);
end;
$$;

create or replace function public.submit_result(
  p_code text,
  p_task_id text,
  p_score_a numeric,
  p_score_b numeric,
  p_token text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id uuid;
  v_payload jsonb;
begin
  select payload into v_payload
  from public.bar_olympics_tournaments
  where code = upper(trim(p_code));

  if v_payload is null then
    raise exception 'Tournament not found';
  end if;

  if not exists (
    select 1
    from jsonb_array_elements(coalesce(v_payload->'tasks','[]'::jsonb)) x
    where x->>'id' = p_task_id
  ) then
    raise exception 'Match task not found';
  end if;

  insert into public.bar_olympics_submissions(tournament_code, task_id, score_a, score_b)
  values (upper(trim(p_code)), p_task_id, p_score_a, p_score_b)
  returning id into v_id;

  return v_id;
end;
$$;

create or replace function public.get_pending_submissions(p_code text, p_admin_key text)
returns table(id uuid, task_id text, score_a numeric, score_b numeric, created_at timestamptz)
language plpgsql
security definer
set search_path = public
as $$
begin
  if not exists (
    select 1 from public.bar_olympics_tournaments
    where code = upper(trim(p_code)) and admin_key = p_admin_key
  ) then
    raise exception 'Organizer authentication failed';
  end if;

  return query
  select s.id, s.task_id, s.score_a, s.score_b, s.created_at
  from public.bar_olympics_submissions s
  where s.tournament_code = upper(trim(p_code)) and s.status = 'pending'
  order by s.created_at;
end;
$$;

create or replace function public.review_submission(p_id uuid, p_code text, p_admin_key text, p_status text)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
begin
  if p_status not in ('approved','rejected') then
    raise exception 'Invalid review status';
  end if;

  if not exists (
    select 1 from public.bar_olympics_tournaments
    where code = upper(trim(p_code)) and admin_key = p_admin_key
  ) then
    raise exception 'Organizer authentication failed';
  end if;

  update public.bar_olympics_submissions
  set status = p_status, reviewed_at = now()
  where id = p_id and tournament_code = upper(trim(p_code));

  return found;
end;
$$;

grant execute on function public.get_tournament_state(text) to anon, authenticated;
grant execute on function public.save_tournament_state(text,text,jsonb) to anon, authenticated;
grant execute on function public.submit_result(text,text,numeric,numeric,text) to anon, authenticated;
grant execute on function public.get_pending_submissions(text,text) to anon, authenticated;
grant execute on function public.review_submission(uuid,text,text,text) to anon, authenticated;

-- V4 notification delivery log
create table if not exists public.bar_olympics_notifications (
  id uuid primary key default gen_random_uuid(),
  tournament_code text not null references public.bar_olympics_tournaments(code) on delete cascade,
  team_id text not null,
  task_id text,
  trigger_type text not null,
  message text not null,
  provider_results jsonb not null default '[]'::jsonb,
  status text not null default 'pending',
  created_at timestamptz not null default now()
);
alter table public.bar_olympics_notifications enable row level security;
revoke all on public.bar_olympics_notifications from anon, authenticated;
