# Deployment Guide — Servicio Bahá'í

## Prerequisites

- [Supabase](https://supabase.com) account (free tier works)
- [Flutter](https://flutter.dev) 3.16+ installed
- Supabase CLI installed: `npm install -g supabase`

## 1. Supabase Project Setup

### Create Project
1. Go to [supabase.com/dashboard](https://supabase.com/dashboard)
2. Create a new project
3. Note your **Project URL** and **anon key** (Settings → API)

### Run Migrations
```bash
cd bahai_app
supabase link --project-ref <your-project-ref>
supabase db push
```

This applies all migrations in order:
- `001_core_schema.sql` — groupings, members, profiles
- `002_activities.sql` — activities table
- `003_diary.sql` — diary entries + audio
- `004_ai_billing.sql` — API keys, chat sessions, billing accounts
- `005_pgvector.sql` — pgvector extension, chunked content, similarity search
- `006_rls_policies.sql` — Row Level Security
- `007_topup_requests.sql` — top-up requests + exchange rates

### Enable pgvector Extension
In Supabase dashboard → Database → Extensions → enable `vector`.

## 2. Edge Functions

### Deploy
```bash
cd supabase/functions

# Deploy all functions
supabase functions deploy deepseek-proxy
supabase functions deploy transcribe
supabase functions deploy stripe-webhook
```

### Set Secrets
```bash
supabase secrets set DEEPSEEK_API_KEY=sk-your-deepseek-key
```

The `deepseek-proxy` function handles:
- Balance checking
- Token deduction with 1.01x markup
- Blocking if balance ≤ 0

## 3. Flutter App Configuration

### Environment Variables
The app reads config from `lib/core/config/app_config.dart`. In production, set via `--dart-define`:

```bash
flutter build apk --release \
  --dart-define=SUPABASE_URL=https://your-project.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=your-anon-key
```

### Build
```bash
# Android
flutter build apk --release

# iOS
flutter build ios --release

# Web (optional)
flutter build web --release
```

## 4. Database Functions

### Exchange Rate
To set the Bs/USD exchange rate (used for top-up conversion):
```sql
INSERT INTO exchange_rates (rate_bs_per_usd, set_by)
VALUES (60.00, '<admin-user-id>');
```

### Pricing
Default pricing is seeded in `004_ai_billing.sql`. To update:
```sql
UPDATE pricing_config
SET base_price_usd = 0.14, markup_multiplier = 1.0100
WHERE model = 'deepseek-flash';
```

## 5. Storage Buckets

Create the following storage bucket in Supabase:
- **diary_audio** — for audio uploads (public)
- Set appropriate RLS policies for user access

## 6. Auth Configuration

In Supabase → Authentication:
- Enable **Email/Password** sign-in
- Configure redirect URLs for magic link (if used)
- Set up email templates for signup confirmation

## 7. Testing the Deployment

1. Install the APK on a test device
2. Register a new account
3. Create a grouping
4. Record a test activity
5. Verify sync works (activity appears after refresh)

## Troubleshooting

| Issue | Solution |
|-------|----------|
| pgvector not available | Enable in Supabase → Database → Extensions |
| Edge Function fails | Check secrets are set: `supabase secrets list` |
| Sync not working | Check `SUPABASE_URL` and `SUPABASE_ANON_KEY` are correct |
| Billing deduction fails | Verify `DEEPSEEK_API_KEY` secret is set |
| RLS blocks queries | Run `006_rls_policies.sql` and verify policies |

## Offline First

The app works 100% offline:
- Activities save locally (Isar DB)
- Diary entries encrypt locally
- Sync engine queues operations and processes when connectivity returns
- Excel .xlsx template available as manual fallback
