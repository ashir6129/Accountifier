-- ============================================================================
-- ACCOUNTIFIER - COMPLETE DATABASE SETUP
-- Run this ONCE on a fresh Supabase project
-- ============================================================================
-- INSTRUCTIONS:
-- 1. Create a new Supabase project at https://supabase.com
-- 2. Go to SQL Editor in the Supabase Dashboard
-- 3. Copy this ENTIRE file and run it
-- 4. Update your app's supabase_config.dart with new URL and anon key
-- ============================================================================

-- Enable required extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================================================
-- DROP EXISTING POLICIES (if re-running on existing database)
-- These will silently fail on fresh database which is expected
-- ============================================================================
DO $$ 
BEGIN
  -- Drop policies if tables exist
  DROP POLICY IF EXISTS "Public read banks" ON banks;
  DROP POLICY IF EXISTS "Public read screen_permissions" ON screen_permissions;
  DROP POLICY IF EXISTS "Full access to admins" ON admins;
  DROP POLICY IF EXISTS "Full access to users" ON users;
  DROP POLICY IF EXISTS "Full access to access_requests" ON access_requests;
  DROP POLICY IF EXISTS "Full access to login_logs" ON login_logs;
  DROP POLICY IF EXISTS "Full access to user_auth_credentials" ON user_auth_credentials;
  DROP POLICY IF EXISTS "Full access to screen_permissions" ON screen_permissions;
  DROP POLICY IF EXISTS "Full access to cp99_entries" ON cp99_entries;
  DROP POLICY IF EXISTS "Full access to cp100_entries" ON cp100_entries;
  DROP POLICY IF EXISTS "Full access to remittance_entries" ON remittance_entries;
  DROP POLICY IF EXISTS "Full access to audit_log" ON audit_log;
  DROP POLICY IF EXISTS "Full access to banks" ON banks;
EXCEPTION WHEN undefined_table THEN
  -- Tables don't exist yet, that's fine for fresh database
  NULL;
END $$;

-- ============================================================================
-- TABLE: admins
-- ============================================================================
CREATE TABLE IF NOT EXISTS admins (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  google_id TEXT UNIQUE NOT NULL,
  email TEXT UNIQUE NOT NULL,
  display_name TEXT NOT NULL DEFAULT 'Admin',
  admin_code TEXT UNIQUE NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_admins_google_id ON admins(google_id);
CREATE INDEX IF NOT EXISTS idx_admins_admin_code ON admins(admin_code);

-- ============================================================================
-- TABLE: users (belong to an admin)
-- ============================================================================
CREATE TABLE IF NOT EXISTS users (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  admin_id UUID NOT NULL REFERENCES admins(id) ON DELETE CASCADE,
  email TEXT NOT NULL,
  display_name TEXT,
  status TEXT CHECK (status IN ('pending', 'approved', 'rejected')) DEFAULT 'pending',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  approved_at TIMESTAMPTZ,
  UNIQUE(admin_id, email)
);

CREATE INDEX IF NOT EXISTS idx_users_admin_id ON users(admin_id);
CREATE INDEX IF NOT EXISTS idx_users_status ON users(status);

-- ============================================================================
-- TABLE: access_requests
-- ============================================================================
CREATE TABLE IF NOT EXISTS access_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  admin_id UUID NOT NULL REFERENCES admins(id) ON DELETE CASCADE,
  email TEXT NOT NULL,
  name TEXT,
  reason TEXT,
  dob DATE,
  status TEXT CHECK (status IN ('pending', 'approved', 'rejected')) DEFAULT 'pending',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  processed_at TIMESTAMPTZ,
  processed_by UUID REFERENCES admins(id)
);

CREATE INDEX IF NOT EXISTS idx_access_requests_admin_id ON access_requests(admin_id);

-- ============================================================================
-- TABLE: login_logs
-- ============================================================================
CREATE TABLE IF NOT EXISTS login_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID,
  admin_id UUID,
  role TEXT CHECK (role IN ('admin', 'user')) NOT NULL,
  email TEXT NOT NULL,
  login_method TEXT DEFAULT 'google',
  login_at TIMESTAMPTZ DEFAULT NOW(),
  logout_at TIMESTAMPTZ,
  ip_address INET,
  device_info TEXT,
  platform TEXT,
  login_status TEXT CHECK (login_status IN ('success', 'failed', 'blocked', 'pending')) NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_login_logs_email ON login_logs(email);

-- ============================================================================
-- TABLE: banks (reference data)
-- ============================================================================
CREATE TABLE IF NOT EXISTS banks (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  bank_code TEXT UNIQUE NOT NULL,
  bank_name TEXT NOT NULL,
  subdivision_code TEXT NOT NULL,
  subdivision_name TEXT,
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_banks_code ON banks(bank_code);

-- ============================================================================
-- TABLE: user_auth_credentials
-- ============================================================================
CREATE TABLE IF NOT EXISTS user_auth_credentials (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  auth_code_hash TEXT NOT NULL,
  auth_salt TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  expires_at TIMESTAMPTZ,
  is_active BOOLEAN DEFAULT true,
  UNIQUE(user_id)
);

-- ============================================================================
-- TABLE: screen_permissions
-- ============================================================================
CREATE TABLE IF NOT EXISTS screen_permissions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  screen_name TEXT NOT NULL,
  can_access BOOLEAN DEFAULT false,
  can_edit BOOLEAN DEFAULT false,
  can_delete BOOLEAN DEFAULT false,
  granted_by UUID REFERENCES admins(id),
  granted_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(user_id, screen_name)
);

CREATE INDEX IF NOT EXISTS idx_screen_perm_user ON screen_permissions(user_id);

-- ============================================================================
-- TABLE: cp99_entries (Receipts)
-- ============================================================================
CREATE TABLE IF NOT EXISTS cp99_entries (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  admin_id UUID NOT NULL REFERENCES admins(id) ON DELETE CASCADE,
  bank_id UUID REFERENCES banks(id),
  user_id UUID REFERENCES users(id),
  
  data_no TEXT NOT NULL,
  data_date DATE NOT NULL,
  payment_date DATE NOT NULL,
  receiving_date DATE,
  scroll_count INTEGER DEFAULT 1,
  amount DECIMAL(15,2) NOT NULL,
  total_amount DECIMAL(15,2),
  bank_code TEXT,
  admin_name TEXT,
  remarks TEXT,
  
  created_at TIMESTAMPTZ DEFAULT NOW(),
  created_by UUID NOT NULL,
  created_by_name TEXT,
  updated_at TIMESTAMPTZ,
  updated_by UUID,
  verified_at TIMESTAMPTZ,
  verified_by UUID REFERENCES admins(id),
  is_verified BOOLEAN DEFAULT false,
  
  UNIQUE(admin_id, data_no, data_date)
);

CREATE INDEX IF NOT EXISTS idx_cp99_admin ON cp99_entries(admin_id);
CREATE INDEX IF NOT EXISTS idx_cp99_bank ON cp99_entries(bank_id);
CREATE INDEX IF NOT EXISTS idx_cp99_date ON cp99_entries(data_date);

-- ============================================================================
-- TABLE: cp100_entries (Payments)
-- ============================================================================
CREATE TABLE IF NOT EXISTS cp100_entries (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  admin_id UUID NOT NULL REFERENCES admins(id) ON DELETE CASCADE,
  bank_id UUID REFERENCES banks(id),
  user_id UUID REFERENCES users(id),
  
  data_no TEXT NOT NULL,
  data_date DATE NOT NULL,
  payment_date DATE NOT NULL,
  receiving_date DATE,
  scroll_count INTEGER DEFAULT 1,
  amount DECIMAL(15,2) NOT NULL,
  total_amount DECIMAL(15,2),
  bank_code TEXT,
  admin_name TEXT,
  remarks TEXT,
  
  created_at TIMESTAMPTZ DEFAULT NOW(),
  created_by UUID NOT NULL,
  created_by_name TEXT,
  updated_at TIMESTAMPTZ,
  updated_by UUID,
  verified_at TIMESTAMPTZ,
  verified_by UUID REFERENCES admins(id),
  is_verified BOOLEAN DEFAULT false,
  
  UNIQUE(admin_id, data_no, data_date)
);

CREATE INDEX IF NOT EXISTS idx_cp100_admin ON cp100_entries(admin_id);
CREATE INDEX IF NOT EXISTS idx_cp100_bank ON cp100_entries(bank_id);
CREATE INDEX IF NOT EXISTS idx_cp100_date ON cp100_entries(data_date);

-- ============================================================================
-- TABLE: remittance_entries
-- ============================================================================
CREATE TABLE IF NOT EXISTS remittance_entries (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  admin_id UUID NOT NULL REFERENCES admins(id) ON DELETE CASCADE,
  bank_id UUID REFERENCES banks(id),
  user_id UUID REFERENCES users(id),
  
  remittance_date DATE NOT NULL,
  data_no TEXT,
  amount DECIMAL(15,2) NOT NULL,
  bank_code TEXT,
  admin_name TEXT,
  remarks TEXT,
  
  created_at TIMESTAMPTZ DEFAULT NOW(),
  created_by UUID NOT NULL,
  created_by_name TEXT,
  updated_at TIMESTAMPTZ,
  updated_by UUID,
  verified_at TIMESTAMPTZ,
  verified_by UUID REFERENCES admins(id),
  is_verified BOOLEAN DEFAULT false
);

CREATE INDEX IF NOT EXISTS idx_remittance_admin ON remittance_entries(admin_id);
CREATE INDEX IF NOT EXISTS idx_remittance_bank ON remittance_entries(bank_id);

-- ============================================================================
-- TABLE: audit_log
-- ============================================================================
CREATE TABLE IF NOT EXISTS audit_log (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  admin_id UUID REFERENCES admins(id),
  user_id UUID REFERENCES users(id),
  action TEXT NOT NULL,
  screen TEXT NOT NULL,
  record_id UUID,
  record_type TEXT,
  old_values JSONB,
  new_values JSONB,
  ip_address INET,
  timestamp TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_audit_admin ON audit_log(admin_id);
CREATE INDEX IF NOT EXISTS idx_audit_timestamp ON audit_log(timestamp DESC);

-- ============================================================================
-- ENABLE RLS ON ALL TABLES
-- ============================================================================
ALTER TABLE admins ENABLE ROW LEVEL SECURITY;
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE access_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE login_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE banks ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_auth_credentials ENABLE ROW LEVEL SECURITY;
ALTER TABLE screen_permissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE cp99_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE cp100_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE remittance_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_log ENABLE ROW LEVEL SECURITY;

-- ============================================================================
-- RLS POLICIES - ALLOW ALL ACCESS FOR AUTHENTICATED + ANON USERS
-- This enables users from ANY network to read/write data
-- ============================================================================

CREATE POLICY "Full access to admins" ON admins FOR ALL USING (true) WITH CHECK (true);
CREATE POLICY "Full access to users" ON users FOR ALL USING (true) WITH CHECK (true);
CREATE POLICY "Full access to access_requests" ON access_requests FOR ALL USING (true) WITH CHECK (true);
CREATE POLICY "Full access to login_logs" ON login_logs FOR ALL USING (true) WITH CHECK (true);
CREATE POLICY "Full access to banks" ON banks FOR ALL USING (true) WITH CHECK (true);
CREATE POLICY "Full access to user_auth_credentials" ON user_auth_credentials FOR ALL USING (true) WITH CHECK (true);
CREATE POLICY "Full access to screen_permissions" ON screen_permissions FOR ALL USING (true) WITH CHECK (true);
CREATE POLICY "Full access to cp99_entries" ON cp99_entries FOR ALL USING (true) WITH CHECK (true);
CREATE POLICY "Full access to cp100_entries" ON cp100_entries FOR ALL USING (true) WITH CHECK (true);
CREATE POLICY "Full access to remittance_entries" ON remittance_entries FOR ALL USING (true) WITH CHECK (true);
CREATE POLICY "Full access to audit_log" ON audit_log FOR ALL USING (true) WITH CHECK (true);

-- ============================================================================
-- SAMPLE BANK DATA
-- ============================================================================
INSERT INTO banks (bank_code, bank_name, subdivision_code, subdivision_name) VALUES
  ('001', 'National Bank of Pakistan', 'NBP-KHI', 'Karachi'),
  ('002', 'Habib Bank Limited', 'HBL-LHR', 'Lahore'),
  ('003', 'United Bank Limited', 'UBL-ISB', 'Islamabad'),
  ('004', 'MCB Bank', 'MCB-KHI', 'Karachi'),
  ('005', 'Allied Bank Limited', 'ABL-LHR', 'Lahore'),
  ('006', 'Bank Alfalah', 'BAF-KHI', 'Karachi'),
  ('007', 'Askari Bank', 'ASKARI-RWP', 'Rawalpindi'),
  ('008', 'Standard Chartered', 'SCB-KHI', 'Karachi'),
  ('009', 'Meezan Bank', 'MEEZAN-KHI', 'Karachi'),
  ('010', 'Faysal Bank', 'FAYSAL-LHR', 'Lahore')
ON CONFLICT (bank_code) DO NOTHING;

-- ============================================================================
-- HELPER FUNCTIONS
-- ============================================================================

CREATE OR REPLACE FUNCTION get_pending_request_count(admin_uuid UUID)
RETURNS INTEGER AS $$
  SELECT COUNT(*)::INTEGER FROM access_requests
  WHERE admin_id = admin_uuid AND status = 'pending';
$$ LANGUAGE SQL SECURITY DEFINER;

CREATE OR REPLACE FUNCTION check_screen_permission(p_user_id UUID, p_screen_name TEXT)
RETURNS BOOLEAN AS $$
  SELECT EXISTS(
    SELECT 1 FROM screen_permissions
    WHERE user_id = p_user_id AND screen_name = p_screen_name AND can_access = true
  );
$$ LANGUAGE SQL SECURITY DEFINER;

-- ============================================================================
-- SETUP COMPLETE!
-- ============================================================================
