-- Secure first-owner bootstrap for the initial private Omni workspace.
-- The browser can call this function only as the designated first owner.
revoke all on table public.workspaces from anon, authenticated;
revoke all on table public.workspace_members from anon, authenticated;
revoke all on table public.board_states from anon, authenticated;

grant select on public.workspaces, public.workspace_members, public.board_states to authenticated;
grant insert, update on public.board_states to authenticated;

create or replace function public.bootstrap_omni_workspace()
returns uuid
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_user_id uuid := auth.uid();
  v_email text := lower(coalesce(auth.jwt() ->> 'email', ''));
  v_workspace_id uuid;
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;

  if v_email <> 'setless04@gmail.com' then
    raise exception 'This account is not authorized to initialize Omni' using errcode = '42501';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(741928301);

  select w.id into v_workspace_id
  from public.workspaces w
  limit 1;

  if v_workspace_id is not null then
    if exists (
      select 1 from public.workspace_members wm
      where wm.workspace_id = v_workspace_id and wm.user_id = v_user_id and wm.role = 'owner'
    ) then
      return v_workspace_id;
    end if;
    raise exception 'The initial Omni workspace has already been initialized' using errcode = '42501';
  end if;

  insert into public.workspaces(name, created_by)
  values ('Omni', v_user_id)
  returning id into v_workspace_id;

  insert into public.workspace_members(workspace_id, user_id, role)
  values (v_workspace_id, v_user_id, 'owner');

  insert into public.board_states(workspace_id, data, updated_by)
  values (v_workspace_id, '{}'::jsonb, v_user_id);

  return v_workspace_id;
end;
$$;

revoke all on function public.bootstrap_omni_workspace() from public, anon;
grant execute on function public.bootstrap_omni_workspace() to authenticated;

-- Until member invitations exist, only the first owner can register.
create or replace function public.omni_restrict_signup()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if lower(coalesce(new.email, '')) <> 'setless04@gmail.com' then
    raise exception 'Omni registration is currently invite-only' using errcode = '42501';
  end if;
  return new;
end;
$$;

revoke all on function public.omni_restrict_signup() from public, anon, authenticated;
drop trigger if exists omni_restrict_signup on auth.users;
create trigger omni_restrict_signup
before insert on auth.users
for each row execute function public.omni_restrict_signup();
