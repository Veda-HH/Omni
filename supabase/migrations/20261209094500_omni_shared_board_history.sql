-- Shared edit history for Omni workspaces.
create table if not exists public.board_history (
  id bigint generated always as identity primary key,
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  version bigint not null,
  updated_by uuid,
  updated_by_email text,
  created_at timestamptz not null default now(),
  data jsonb not null
);
create index if not exists board_history_workspace_created_idx
  on public.board_history(workspace_id, created_at desc);
alter table public.board_history enable row level security;
drop policy if exists "Workspace members can read board history" on public.board_history;
create policy "Workspace members can read board history"
  on public.board_history for select to authenticated
  using (exists (
    select 1 from public.workspace_members wm
    where wm.workspace_id = board_history.workspace_id
      and wm.user_id = (select auth.uid())
  ));
grant select on public.board_history to authenticated;

create or replace function public.capture_board_history()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $function$
begin
  insert into public.board_history(workspace_id, version, updated_by, updated_by_email, data)
  values (
    new.workspace_id,
    new.version,
    new.updated_by,
    lower(coalesce(auth.jwt() ->> 'email','')),
    new.data
  );
  return new;
end;
$function$;
drop trigger if exists capture_board_history_after_update on public.board_states;
create trigger capture_board_history_after_update
after update of data on public.board_states
for each row when (old.data is distinct from new.data)
execute function public.capture_board_history();

insert into public.board_history(workspace_id, version, updated_by, updated_by_email, data)
select b.workspace_id, b.version, b.updated_by, u.email, b.data
from public.board_states b
left join auth.users u on u.id=b.updated_by
where not exists (
  select 1 from public.board_history h where h.workspace_id=b.workspace_id
);
do $$
begin
  alter publication supabase_realtime add table public.board_history;
exception when duplicate_object then null;
end $$;
