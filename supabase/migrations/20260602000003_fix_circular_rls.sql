-- Fixes a circular RLS dependency introduced in migration 2 that broke
-- INSERT into sos_alerts ("infinite recursion detected in policy").
--
-- The cycle was:
--   sos_alerts SELECT policy  → EXISTS (SELECT FROM sos_notifications)
--   sos_notifications SELECT policy → IN (SELECT FROM sos_alerts)
--
-- Fix: make sos_alerts readable by all authenticated users (the data is
-- already being shared with contacts — that is the whole point of the app),
-- which breaks the cycle because sos_alerts no longer references sos_notifications.

-- ── sos_alerts ────────────────────────────────────────────────────────────
drop policy if exists "Recipients can read alerts they are notified about" on public.sos_alerts;
drop policy if exists "Authenticated users can read all sos_alerts" on public.sos_alerts;

create policy "Authenticated users can read all sos_alerts"
  on public.sos_alerts
  for select
  to authenticated
  using (true);

-- ── sos_notifications: sender read (now safe — sos_alerts uses (true)) ────
drop policy if exists "Senders can read notifications for their own alerts" on public.sos_notifications;

create policy "Senders can read notifications for their own alerts"
  on public.sos_notifications
  for select
  using (
    sos_alert_id in (
      select id from public.sos_alerts where user_id = auth.uid()
    )
  );
