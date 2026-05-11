# Guía de Despliegue — Bahá'í Community App

## Requisitos Previos

- Flutter SDK >= 3.16.0
- Dart SDK >= 3.2.0
- Cuenta de Supabase (https://supabase.com)
- Cuenta de Stripe (opcional, para billing)
- Clave API de DeepSeek (para chat IA)
- Clave API de Deepgram/Gladia/AssemblyAI (para transcripción)
- Google Cloud Project (para Sheets integration)

## 1. Configuración de Supabase

### 1.1 Crear proyecto en Supabase

1. Ve a https://app.supabase.com y crea un nuevo proyecto.
2. Anota la `URL` y `anon key` del proyecto.

### 1.2 Ejecutar migraciones SQL

Ejecuta los siguientes archivos en orden en el SQL Editor de Supabase:

1. `supabase/migrations/001_core_schema.sql` — Tablas base, enums, triggers
2. `supabase/migrations/002_activities.sql` — Actividades y auditoría
3. `supabase/migrations/003_diary.sql` — Diario y audio
4. `supabase/migrations/004_ai_billing.sql` — IA y billing
5. `supabase/migrations/005_pgvector.sql` — Vector embeddings (requiere habilitar pgvector)
6. `supabase/migrations/006_rls_policies.sql` — Políticas de seguridad

### 1.3 Habilitar pgvector

En el dashboard de Supabase: Database → Extensions → buscar "vector" → habilitar.

### 1.4 Configurar Storage Buckets

Crear un bucket llamado `diary_audio` con políticas RLS (incluidas en `006_rls_policies.sql`).

## 2. Desplegar Edge Functions

```bash
# Instalar Supabase CLI
npm install -g supabase

# Iniciar sesión
supabase login

# Vincular proyecto
supabase link --project-ref <tu-project-ref>

# Desplegar funciones
supabase functions deploy transcribe
supabase functions deploy deepseek-proxy
supabase functions deploy generate-embeddings
supabase functions deploy stripe-webhook
supabase functions deploy sheets-export
```

### Variables de entorno requeridas:

```
# En Supabase Dashboard → Settings → API
SUPABASE_URL=https://<project>.supabase.co
SUPABASE_SERVICE_ROLE_KEY=<service_role_key>

# API Keys para Edge Functions
DEEPSEEK_API_KEY=<tu-deepseek-api-key>
STRIPE_SECRET_KEY=<tu-stripe-secret-key>
STRIPE_WEBHOOK_SECRET=<tu-stripe-webhook-secret>
```

## 3. Configuración de Stripe

1. Crea cuenta en https://stripe.com
2. Crea productos para recargas de saldo
3. Configura webhook apuntando a `https://<project>.supabase.co/functions/v1/stripe-webhook`
4. Eventos: `checkout.session.completed`, `charge.refunded`

## 4. Configuración de Google Sheets

1. Crea proyecto en Google Cloud Console
2. Habilita Google Sheets API y Google Drive API
3. Crea credenciales OAuth 2.0
4. Configura la pantalla de consentimiento
5. Agrega `GOOGLE_CLIENT_ID` a las variables de entorno

## 5. Configuración de Flutter

### 5.1 Variables de entorno

Crea un archivo `.env` en la raíz del proyecto:

```
SUPABASE_URL=https://<project>.supabase.co
SUPABASE_ANON_KEY=<anon-key>
STRIPE_PUBLISHABLE_KEY=<stripe-pub-key>
GOOGLE_CLIENT_ID=<google-client-id>
```

O compila con:

```bash
flutter build apk --dart-define=SUPABASE_URL=https://... --dart-define=SUPABASE_ANON_KEY=...
```

### 5.2 Generar código

```bash
cd bahai_app
flutter pub get
dart run build_runner build --delete-conflicting-outputs
```

### 5.3 Ejecutar

```bash
# Desarrollo
flutter run

# Web
flutter run -d chrome

# Producción Android
flutter build apk --release

# Producción iOS
flutter build ios --release
```

## 6. Verificación

1. Registro de usuario funcional
2. Creación de agrupación con sectores/ciclos
3. Registro de actividad con todos los campos
4. Sincronización offline → online
5. Cifrado de diario con contraseña
6. Transcripción de audio vía API
7. Chat IA con RAG funcional
8. Recarga de saldo Stripe y deducción de tokens
9. Exportación a Google Sheets bidireccional

## 7. Monitoreo

- Supabase Dashboard → Database → logs
- Supabase Dashboard → Edge Functions → logs
- Stripe Dashboard → Developers → Events
