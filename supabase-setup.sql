-- Run in the Supabase SQL editor for your FlipQuest project.
create table if not exists public.flip_players (
 id uuid primary key references auth.users(id) on delete cascade,
 username text not null check (char_length(username) between 1 and 40),
 progress jsonb not null default '{}'::jsonb,
 updated_at timestamptz not null default now()
);
alter table public.flip_players enable row level security;
create or replace function public.flip_is_owner() returns boolean language sql stable set search_path='' as $$ select auth.uid() = '182bef1c-1e3c-4a89-9566-0fa966291357'::uuid $$;
create policy "read own or owner" on public.flip_players for select to authenticated using (id=auth.uid() or public.flip_is_owner());
create policy "insert own" on public.flip_players for insert to authenticated with check (id=auth.uid());
create policy "update own" on public.flip_players for update to authenticated using (id=auth.uid()) with check(id=auth.uid());
create table if not exists public.flip_rewards (
 id bigint generated always as identity primary key,
 player_id uuid not null references auth.users(id) on delete cascade,
 kind text not null check (kind in ('coins','str','skin','pet','boost','xp')),
 item text,
 amount integer not null check(amount between 1 and 1000000000),
 created_at timestamptz not null default now()
);
alter table public.flip_rewards enable row level security;
create policy "owner grants" on public.flip_rewards for insert to authenticated with check(public.flip_is_owner());
create policy "read own rewards or owner" on public.flip_rewards for select to authenticated using(player_id=auth.uid() or public.flip_is_owner());
create or replace function public.flip_register_player() returns trigger language plpgsql security definer set search_path='' as $$ begin insert into public.flip_players(id,username) values(new.id,'Player-'||left(new.id::text,8)) on conflict do nothing; return new; end $$;
drop trigger if exists flip_register on auth.users;
create trigger flip_register after insert on auth.users for each row execute function public.flip_register_player();
insert into public.flip_players(id,username) select id,'Player-'||left(id::text,8) from auth.users on conflict do nothing;
grant select,insert,update on public.flip_players to authenticated;
grant select,insert on public.flip_rewards to authenticated;
grant usage,select on sequence public.flip_rewards_id_seq to authenticated;
-- Rewards are durable records; the game must apply each reward once using its saved progress.
