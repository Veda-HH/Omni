-- Index the workspace ownership and board updater foreign keys.
-- These are used by joins and become more valuable as workspace counts grow.
create index if not exists workspaces_created_by_idx
  on public.workspaces(created_by);

create index if not exists board_states_updated_by_idx
  on public.board_states(updated_by);
