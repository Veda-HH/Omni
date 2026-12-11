-- Keep the board version aligned with actual snapshot changes.
-- The history trigger records only changed JSON snapshots, so metadata-only
-- updates must not advance the version counter.
create or replace function public.set_board_state_metadata()
returns trigger
language plpgsql
set search_path to 'pg_catalog'
as $function$
begin
  new.updated_at := now();
  if tg_op = 'UPDATE' then
    if new.data is distinct from old.data then
      new.version := old.version + 1;
    else
      new.version := old.version;
    end if;
  end if;
  return new;
end;
$function$;
