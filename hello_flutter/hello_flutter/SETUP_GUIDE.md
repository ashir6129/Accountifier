# Accountifier - Database Setup Guide

## Step-by-Step Instructions

### Step 1: Create Supabase Project
1. Go to **https://supabase.com**
2. Sign in with GitHub
3. Click **"New Project"**
4. Enter project name: `accountifier`
5. Set a strong database password (save it!)
6. Select region closest to your users
7. Click **"Create new project"**
8. Wait 2-3 minutes for setup

### Step 2: Run the SQL Setup
1. In Supabase Dashboard, go to **SQL Editor** (left sidebar)
2. Click **"New Query"**
3. Copy the ENTIRE contents of `SETUP_DATABASE.sql`
4. Paste into the SQL editor
5. Click **"Run"** (or Ctrl+Enter)
6. ✅ Should see "Success" message

### Step 3: Get Your API Keys
1. Go to **Settings → API** (left sidebar)
2. Copy these values:
   - **Project URL**: `https://xxxxx.supabase.co`
   - **anon public key**: `eyJhbGciOiJIUzI1NiIsInR...`

### Step 4: Update the App
Edit this file in your Flutter project:
```
lib/core/supabase_config.dart
```

Replace these values:
```dart
static const String supabaseUrl = 'YOUR_PROJECT_URL';
static const String supabaseAnonKey = 'YOUR_ANON_KEY';
```

### Step 5: Enable Google Auth (Optional)
1. Go to **Authentication → Providers**
2. Enable **Google**
3. Add your Google OAuth credentials

---

## ✅ That's It!

Users can now access from **any network** - same internet connection is NOT required.

The app uses Supabase's cloud database which is accessible from anywhere with internet.
