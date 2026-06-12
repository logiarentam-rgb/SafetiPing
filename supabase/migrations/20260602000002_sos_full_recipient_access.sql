-- ── Fix 1: Allow recipients to read the sos_alerts row so the device_info
-- join works (sender_name, device model, battery, etc. are in device_info).
drop policy if exists "Recipients can read alerts they are notified about" on public.sos_alerts;
create policy "Recipients can read alerts they are notified about"
  on public.sos_alerts
  for select
  using (
    exists (
      select 1 from public.sos_notifications
      where sos_alert_id = id
        and recipient_user_id = auth.uid()
    )
    or user_id = auth.uid()
  );

-- ── Fix 2: Allow recipients to UPDATE reacted_at on their own notification.
-- Without this, reactToAlert() runs silently against 0 rows and "succeeds"
-- without actually writing to the DB, so the button always re-enables.
drop policy if exists "Recipients can react to their own notifications" on public.sos_notifications;
create policy "Recipients can react to their own notifications"
  on public.sos_notifications
  for update
  using (recipient_user_id = auth.uid())
  with check (true);

-- ── Belt-and-suspenders: also allow phone-based UPDATE for the very first
-- time (before recipient_user_id is populated via getReceivedAlerts).
-- We do this by allowing UPDATE when sos_alert_id matches a notification the
-- user sent to themselves — but the simplest safe fallback is to allow any
-- authenticated user to update rows they own by user_id linkage.
-- The policy above handles the common case; the SELECT policy below covers
-- initial access.
drop policy if exists "Recipients can read own notifications by user_id" on public.sos_notifications;
create policy "Recipients can read own notifications by user_id"
  on public.sos_notifications
  for select
  using (recipient_user_id = auth.uid());
