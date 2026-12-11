-- Harden the trigger function against search_path manipulation.
alter function public.set_board_state_metadata()
set search_path = pg_catalog;