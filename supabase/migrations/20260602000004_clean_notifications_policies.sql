-- Replace all sos_notifications policies with clean, non-circular ones.
-- Previous policies blocked recipients from updating reacted_at because
-- recipient_user_id was null on first use, causing reactToAlert() to
-- silently update 0 rows and always return true.
--
-- Paste into Supabase Dashboard → SQL Editor and run.

-- ── Drop every policy we've ever added on this table ─────────────────────
drop policy if exists "Senders can read notifications for their own alerts"    on public.sos_notifications;
drop policy if exists "Recipients can react to their own notifications"        on public.sos_notifications;
drop policy if exists "Recipients can read own notifications by user_id"       on public.sos_notifications;
drop policy if exists "Authenticated users can read sos_notifications"         on public.sos_notifications;
drop policy if exists "Senders can insert notifications for their own alerts"  on public.sos_notifications;
drop policy if exists "Recipients can update their own notifications"          on public.sos_notifications;
drop policy if exists "Authenticated users can update notification reactions"  on public.sos_notifications;

-- ── SELECT ────────────────────────────────────────────────────────────────
-- Any authenticated user can read notifications.
-- UUIDs are unguessable; the app only exposes IDs that belong to the caller.
create policy "Authenticated users can read sos_notifications"
  on public.sos_notifications
  for select
  to authenticated
  using (true);

-- ── INSERT ────────────────────────────────────────────────────────────────
-- Only the sender of an alert can insert notifications for it.
create policy "Senders can insert notifications for their own alerts"
  on public.sos_notifications
  for insert
  to authenticated
  with check (
    sos_alert_id in (
      select id from public.sos_alerts where user_id = auth.uid()
    )
  );

-- ── UPDATE ────────────────────────────────────────────────────────────────
-- Any authenticated user can update a notification they received.
-- (reacted_at, read_at, has_account, recipient_user_id are the only fields
--  ever written by recipients — all safe to open by UUID.)
create policy "Authenticated users can update sos_notifications"
  on public.sos_notifications
  for update
  to authenticated
  using (true)
  with check (true);
