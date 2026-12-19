-- Run in Supabase SQL Editor after creating a project.

create table if not exists public.shops (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.parts (
  id text primary key,
  shop_id uuid not null references public.shops(id) on delete cascade,
  data jsonb not null,
  updated_at timestamptz not null default now()
);

create table if not exists public.movements (
  id text primary key,
  shop_id uuid not null references public.shops(id) on delete cascade,
  data jsonb not null,
  timestamp timestamptz not null default now()
);

alter table public.shops enable row level security;
alter table public.parts enable row level security;
alter table public.movements enable row level security;

drop policy if exists "shops own row" on public.shops;
drop policy if exists "parts own account" on public.parts;
drop policy if exists "movements own account" on public.movements;

create policy "shops own row" on public.shops
  for all using (id = auth.uid()) with check (id = auth.uid());
create policy "parts own account" on public.parts
  for all using (shop_id = auth.uid()) with check (shop_id = auth.uid());
create policy "movements own account" on public.movements
  for all using (shop_id = auth.uid()) with check (shop_id = auth.uid());

grant usage on schema public to authenticated;
grant select, insert, update, delete on public.shops, public.parts, public.movements to authenticated;

create or replace function public.ensure_shop()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.shops(id, name)
  values (new.id, coalesce(new.raw_user_meta_data->>'shop_name', new.email))
  on conflict (id) do update set
    name = excluded.name,
    updated_at = now();
  return new;
end;
$$;

insert into public.shops(id, name)
select id, coalesce(raw_user_meta_data->>'shop_name', email)
from auth.users
on conflict (id) do update set
  name = excluded.name,
  updated_at = now();

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.ensure_shop();
