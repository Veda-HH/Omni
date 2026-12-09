-- The initial workspace has already been provisioned. The browser app no longer calls this bootstrap RPC.
-- Remove client execution rights from this privileged SECURITY DEFINER function.
revoke all on function public.bootstrap_omni_workspace() from public, anon, authenticated;
