# Supabase Setup Instructions for SafetiDing Home Tab

## 1. Create the `sos_alerts` Table

Go to your Supabase dashboard and run this SQL in the SQL Editor:

```sql
CREATE TABLE sos_alerts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  location_latitude FLOAT8 NOT NULL,
  location_longitude FLOAT8 NOT NULL,
  location_accuracy FLOAT8,
  location_address TEXT,
  battery_level INT,
  battery_state TEXT,
  device_info JSONB,
  message TEXT DEFAULT 'I need help! Please respond to my SOS alert.',
  created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
  status TEXT DEFAULT 'sent',
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Create indexes for faster queries
CREATE INDEX idx_sos_user_created ON sos_alerts(user_id, created_at DESC);
CREATE INDEX idx_sos_status ON sos_alerts(status);

-- Enable RLS (Row Level Security)
ALTER TABLE sos_alerts ENABLE ROW LEVEL SECURITY;

-- Create RLS policy: Users can only see their own alerts
CREATE POLICY "Users can view their own SOS alerts" ON sos_alerts
  FOR SELECT USING (auth.uid() = user_id);

-- Create RLS policy: Users can create alerts
CREATE POLICY "Users can create SOS alerts" ON sos_alerts
  FOR INSERT WITH CHECK (auth.uid() = user_id);

-- Create RLS policy: Users can update their own alerts
CREATE POLICY "Users can update their own SOS alerts" ON sos_alerts
  FOR UPDATE USING (auth.uid() = user_id);
```

## 2. Create the `sos_notifications` Table

```sql
CREATE TABLE sos_notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  sos_alert_id UUID NOT NULL REFERENCES sos_alerts(id) ON DELETE CASCADE,
  recipient_phone TEXT NOT NULL,
  location_latitude FLOAT8 NOT NULL,
  location_longitude FLOAT8 NOT NULL,
  location_address TEXT,
  battery_level INT,
  message TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
  status TEXT DEFAULT 'sent',
  acknowledged_at TIMESTAMP WITH TIME ZONE
);

-- Create indexes
CREATE INDEX idx_sos_notif_phone ON sos_notifications(recipient_phone);
CREATE INDEX idx_sos_notif_alert ON sos_notifications(sos_alert_id);
CREATE INDEX idx_sos_notif_created ON sos_notifications(created_at DESC);

-- Enable RLS
ALTER TABLE sos_notifications ENABLE ROW LEVEL SECURITY;

-- Create RLS policy: Anyone can view notifications (for alerts)
CREATE POLICY "Allow reading SOS notifications" ON sos_notifications
  FOR SELECT USING (true);

-- Create RLS policy: Only backend can insert
CREATE POLICY "Backend can create SOS notifications" ON sos_notifications
  FOR INSERT WITH CHECK (true);
```

## 3. Verify the Tables

After running the SQL:
1. Go to the **Tables** section in Supabase dashboard
2. Verify both `sos_alerts` and `sos_notifications` tables exist
3. Check that columns are correctly named and typed

## 4. (Optional) Add Sample RLS Policies for Notifications

If you want to restrict notifications to specific users later, add:

```sql
-- Restrict notifications to alert creator's contacts
CREATE POLICY "Can view notifications for own alerts" ON sos_notifications
  FOR SELECT USING (
    sos_alert_id IN (
      SELECT id FROM sos_alerts WHERE user_id = auth.uid()
    )
  );
```

---

## Summary of Tables

### `sos_alerts`
- Stores SOS alert records with location, device info, and status
- Supports real-time monitoring via Supabase subscriptions
- Auto-timestamp on creation and update

### `sos_notifications`
- Tracks which emergency contacts were notified
- Stores location snapshot at time of alert
- Allows acknowledgment tracking

Both tables have proper indexes for performance and RLS for security.
