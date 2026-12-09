-- Record the approved second Omni member and secure shared-workspace join flow.
-- Registration remains invite-only; only these two exact email addresses are allowed.

create or replace function public.omni_restrict_signup()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if lower(coalesce(new.email, '')) not in ('setless04@gmail.com', 'bakunasjay@gmail.com') then
    raise exception 'Omni registration is invite-only' using errcode = '42501';
  end if;
  return new;
end;
$$;

create or replace function public.join_omni_workspace()
returns uuid
language plpgsql
security definer
set search_path = pg_catalog
as $$
declare
  v_user_id uuid := auth.uid();
  v_email text := lower(coalesce(auth.jwt() ->> 'email', ''));
  v_workspace_id uuid;
  v_role text;
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;

  if v_email not in ('setless04@gmail.com', 'bakunasjay@gmail.com') then
    raise exception 'This email is not authorized for Omni' using errcode = '42501';
  end if;

  select w.id into v_workspace_id
  from public.workspaces w
  join public.workspace_members owner_member
    on owner_member.workspace_id = w.id
   and owner_member.role = 'owner'
  join auth.users owner_user
    on owner_user.id = owner_member.user_id
   and lower(owner_user.email) = 'setless04@gmail.com'
  limit 1;

  if v_workspace_id is null then
    raise exception 'The Omni owner workspace has not been initialized' using errcode = 'P0002';
  end if;

  v_role := case when v_email = 'setless04@gmail.com' then 'owner' else 'member' end;

  insert into public.workspace_members(workspace_id, user_id, role)
  values (v_workspace_id, v_user_id, v_role)
  on conflict (workspace_id, user_id) do nothing;

  return v_workspace_id;
end;
$$;

revoke all on function public.join_omni_workspace() from public, anon;
grant execute on function public.join_omni_workspace() to authenticated;
