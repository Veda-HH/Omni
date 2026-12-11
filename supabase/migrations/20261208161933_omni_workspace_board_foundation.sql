-- OmniApp: initial private workspace and shared-board foundation
-- Safe to apply to an empty Omni Supabase project. No user or board data is inserted.

create table public.workspaces (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.workspace_members (
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'member' check (role in ('owner', 'admin', 'member')),
  created_at timestamptz not null default now(),
  primary key (workspace_id, user_id)
);

create index workspace_members_user_id_idx
  on public.workspace_members(user_id);

create table public.board_states (
  workspace_id uuid primary key references public.workspaces(id) on delete cascade,
  data jsonb not null default '{}'::jsonb,
  version bigint not null default 1 check (version > 0),
  updated_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default now()
);

create or replace function public.set_board_state_metadata()
returns trigger
language plpgsql
as $$
begin
  new.updated_at := now();
  if tg_op = 'UPDATE' then
    new.version := old.version + 1;
  end if;
  return new;
end;
$$;

create trigger board_states_set_metadata
before insert or update on public.board_states
for each row execute function public.set_board_state_metadata();

alter table public.workspaces enable row level security;
alter table public.workspace_members enable row level security;
alter table public.board_states enable row level security;

-- Users can only see workspaces they belong to.
create policy "Members can read their workspaces"
on public.workspaces
for select
to authenticated
using (
  exists (
    select 1 from public.workspace_members wm
    where wm.workspace_id = workspaces.id
      and wm.user_id = (select auth.uid())
  )
);

-- A user can see their own membership rows. Membership changes are provisioned
-- by an owner through trusted administration, not by arbitrary client requests.
create policy "Users can read their own memberships"
on public.workspace_members
for select
to authenticated
using (user_id = (select auth.uid()));

-- All workspace members can read and update the shared board.
create policy "Members can read shared board"
on public.board_states
for select
to authenticated
using (
  exists (
    select 1 from public.workspace_members wm
    where wm.workspace_id = board_states.workspace_id
      and wm.user_id = (select auth.uid())
  )
);

create policy "Members can create shared board"
on public.board_states
for insert
to authenticated
with check (
  exists (
    select 1 from public.workspace_members wm
    where wm.workspace_id = board_states.workspace_id
      and wm.user_id = (select auth.uid())
  )
);

create policy "Members can update shared board"
on public.board_states
for update
to authenticated
using (
  exists (
    select 1 from public.workspace_members wm
    where wm.workspace_id = board_states.workspace_id
      and wm.user_id = (select auth.uid())
  )
)
with check (
  exists (
    select 1 from public.workspace_members wm
    where wm.workspace_id = board_states.workspace_id
      and wm.user_id = (select auth.uid())
  )
);

-- Explicit API grants; RLS remains the actual row-level security boundary.
grant usage on schema public to authenticated;
grant select on public.workspaces, public.workspace_members, public.board_states to authenticated;
grant insert, update on public.board_states to authenticated;

-- Enable Postgres Changes for the shared board without replacing the publication.
do $$
begin
  if exists (
    select 1 from pg_publication where pubname = 'supabase_realtime'
  ) and not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'board_states'
  ) then
    alter publication supabase_realtime add table public.board_states;
  end if;
end;
$$;
