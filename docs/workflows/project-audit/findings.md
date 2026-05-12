# Findings — Auditoría de Proyecto bahai_app

## Resumen Ejecutivo

Auditoría completa ejecutada en 10 fases. Hallazgos consolidados:

| Severidad | Count | Impacto |
|-----------|-------|---------|
| 🔴 Critical | 16 | Bloquea deploy / corrompe datos / viola privacidad |
| 🟠 High | 11 | Riesgo alto de bugs en producción |
| 🟡 Medium | 8 | Deuda técnica y code smells |
| 🟢 Low | 9 | Cosmético / mejoras |

---

## 🔴 Critical

### C1. `path_provider` no declarado (11 lint issues)
**Archivos:** `injection_container.dart:4`, `reports_screen.dart:4`, `excel_service.dart:4`, `audio_recorder_service.dart:3`, `supabase_diary_repository.dart:3`
Importa `package:path_provider` pero NO está en `pubspec.yaml`. App no compila con análisis estricto.
**Fix:** `path_provider: ^2.1.2` en dependencies.

### C2. `freezed_annotation` no declarado (6 lint issues)
**Archivos:** Las 6 entidades en `lib/domain/entities/`
**Fix:** `freezed_annotation: ^2.4.1` en dependencies.

### C3. JSON key mismatch: snake_case DB vs camelCase Freezed (ALL entities)
**Archivos:** Todas las entidades en `lib/domain/entities/` + sus repositorios Supabase.
TODAS las entidades Freezed tienen campos camelCase (ej: `groupingId`, `userId`, `createdByAdminId`) pero la DB Supabase y sus migraciones SQL usan snake_case (`grouping_id`, `user_id`, `created_by_admin_id`). Ninguna entidad tiene `@JsonKey(name: 'snake_case')`. `Activity.fromJson()`, `Grouping.fromJson()`, `TopUpRequest.fromJson()`, etc., todas fallan en runtime cuando se alimentan con datos de Supabase.
**Fix:** Agregar `@JsonKey(name: '...')` a cada campo o implementar capa de adaptación snake→camel.

### C4. Sync Engine: silent cloud-wins data loss
**Archivo:** `lib/data/sync/sync_engine.dart:295-297`
Cuando la versión cloud es más nueva, `_pullFromCloud()` sobreescribe la versión local SILENCIOSAMENTE. No se marca conflicto, no se notifica al usuario, los cambios locales se pierden para siempre. Cualquier escenario multi-dispositivo con ediciones offline es explotable.
**Fix:** Detectar si local tiene cambios no sincronizados antes de sobreescribir. Marcar conflicto bidireccionalmente.

### C5. Sync Engine: `updatedAt` nunca se actualiza en modificaciones locales
**Archivo:** `lib/data/sync/sync_engine.dart` + `ActivityLocal` (Isar)
Cuando el usuario edita una actividad local, `updatedAt` queda en null o stale. En `_pullFromCloud()`, `local.updatedAt ?? DateTime(2000)` hace que el cloud SIEMPRE sea más nuevo → silent overwrite (C4). Esto amplifica el bug C4.
**Fix:** Actualizar `ActivityLocal.updatedAt = DateTime.now()` en cada `enqueueOperation`.

### C6. Sync Engine: pull reporta "success" incluso con fallo parcial
**Archivo:** `lib/data/sync/sync_engine.dart:314-315, 86`
`_pullFromCloud()` tiene un catch-all que loguea warning y NO rethrow. El `synchronize()` externo siempre reporta `'Sync completed successfully'`, incluso si la mitad de los groupings fallaron.
**Fix:** Rethrow o track partial success flag.

### C7. `changePassword()` destruye acceso a datos (CORRUPCIÓN DE DATOS)
**Archivo:** `lib/data/local/encryption/encryption_service.dart:93-96`
`changePassword()` llama a `initialize()` que genera NUEVO salt y NUEVA clave, pero NO re-encripta las entradas existentes. Los datos encriptados con `oldKey` se vuelven irrecuperables porque el salt original se SOBRESCRIBE.
**Fix:** Re-encriptar todas las entradas con la nueva clave ANTES de reemplazar el salt.

### C8. `indexDiaryEntries()` ignora consentimiento RAG (VIOLACIÓN DE PRIVACIDAD)
**Archivo:** `lib/data/ai/rag_service.dart:62-90`
Hardcodea `consent_granted: true` sin consultar NUNCA la tabla `indexing_consent`. La pantalla de consentimiento es decorativa — todos los datos se indexan sin importar la configuración del usuario.
**Fix:** Verificar `indexing_consent` antes de indexar. Respetar el consentimiento por carpeta/grouping.

### C9. `encryptionIv`/`encryptionTag` nullable vs NOT NULL en DB
**Archivo:** `lib/domain/entities/diary_entry.dart` + `supabase/migrations/003_diary.sql`
La entidad `DiaryEntry` permite null para `encryptionIv` y `encryptionTag`, pero la columna DB es `NOT NULL`. Si se intenta sincronizar una entrada con estos campos null, la inserción SQL falla.
**Fix:** Hacerlos required en la entidad o permitir null en la migración.

### C10. `_toDomain()` pierde crypto parameters
**Archivo:** `lib/data/cloud/supabase/supabase_diary_repository.dart:436-458`
Al convertir de `DiaryEntryLocal` (Isar) a `DiaryEntry` (domain), `encryptionIv` y `encryptionTag` nunca se copian. El objeto resultante no puede ser re-encriptado ni sincronizado correctamente.
**Fix:** Copiar explícitamente `encryptionIv` y `encryptionTag` en `_toDomain()`.

### C11. Sync Engine: retry timer cancellation bug
**Archivo:** `lib/data/sync/sync_engine.dart:413`
`_scheduleRetry()` cancela el timer anterior con `_retryTimer?.cancel()`. Si múltiples operaciones fallan, solo la última recibe su retry. Las demás quedan abandonadas hasta el próximo ciclo (5 min).
**Fix:** Usar per-operation timers o una cola de reintentos.

### C12. 41 errores de tipo en sync_engine.dart (lint)
**Archivo:** `lib/data/sync/sync_engine.dart:319-372`
Parámetros tipados como `dynamic` en vez de `Activity`. `_insertCloudActivity(dynamic cloud)` y `_updateLocalFromCloud(ActivityLocal local, dynamic cloud)`. Refactoring hazard.
**Fix:** Cambiar `dynamic` → `Activity`.

### C13. 12 errores de tipo en excel_screen.dart (lint)
**Archivo:** `lib/presentation/screens/admin/excel_screen.dart:45-122`
Valores de `Map<String, dynamic>` pasados sin cast a parámetros tipados de `Activity`.
**Fix:** Casts explícitos o usar `Activity.fromJson()`.

---

## 🟠 High

### H1. Sync Engine usa client-clock para LWW (no server clock)
**Archivo:** `lib/data/sync/sync_engine.dart:290-291`
`updatedAt` es seteado por el cliente (`DateTime.now().toIso8601String()`). Dispositivos con relojes desincronizados (30-60s drift mobile común) producen LWW incorrecto.
**Fix:** Leer `updated_at` del servidor después de push, o usar server-side timestamp.

### H2. Sync Engine: `_toLocal()` con campos duplicados/triplicados
**Archivo:** `lib/data/cloud/supabase/supabase_activity_repository.dart:37-69`
`notes` asignado 3 veces, `templateId` y `customDataJson` 2 veces. Copy-paste error. Funcionalmente benigno pero indica merge sloppy.
**Fix:** Limpiar asignaciones duplicadas.

### H3. RAG search sin consentimiento client-side
**Archivo:** `lib/data/ai/rag_service.dart:93-131`
`searchSimilar()` delega todo el filtrado al RPC del servidor. Si el servidor no filtra por consentimiento, cualquier chunk indexado es buscable sin restricción.
**Fix:** Agregar filtro `consent_granted = true` en la query RPC del servidor.

### H4. `decryptData()` exceptions silenciados en callers
**Archivo:** `lib/data/cloud/supabase/supabase_diary_repository.dart:286, 439-440`
`_decryptSafe()` y los catch de `_toDomain()` tragan TODAS las excepciones de descifrado. Si el ciphertext está corrupto (ej: por el bug de `changePassword()`), el usuario ve texto basura encriptada sin advertencia.
**Fix:** Distinguir error de descifrado de ciphertext corrupto vs clave incorrecta. Notificar al usuario.

### H5. Export diary: plaintext en disco, password sin usar
**Archivo:** `lib/data/cloud/supabase/supabase_diary_repository.dart:233-250`
El export JSON escribe contenido desencriptado en disco. El parámetro `password` se acepta pero no se usa para encriptar el export.
**Fix:** Implementar encriptación del export con password, o eliminar el parámetro muerto.

### H6. `non_bool_condition` real bug
**Archivo:** `lib/presentation/screens/diary/diary_list_screen.dart:66`
`if (json)` donde json es `Map` — siempre truthy. Lógica incorrecta.
**Fix:** `if (json != null)` o `if (json.isNotEmpty)`.

### H7. Activity sync: full refresh en vez de delta (scalability)
**Archivo:** `lib/data/sync/sync_engine.dart:274`
Cada sync descarga TODAS las actividades de TODOS los groupings. Con 1000 actividades/grupo, 10MB+ por sync. Con sync cada 5 minutos, ~3GB/día/device.
**Fix:** Filtrar por `updated_at > lastSyncTimestamp`.

---

## 🟡 Medium

### M1. `encryptionTag` siempre vacío (confusión de esquema)
**Archivo:** `lib/data/cloud/supabase/supabase_diary_repository.dart:87-91`
`encryptData()` produce `{"iv":..., "ct":...}` sin campo `tag`. El auth tag de GCM está embebido dentro de `ct`. `meta['tag']` siempre es null → `encryptionTag = ''`. Campo inútil.
**Fix:** Extraer auth tag del output de GCM si se necesita server-side, o eliminar el campo del esquema.

### M2. PBKDF2 100k iteraciones (OWASP 2017 mínimo)
**Archivo:** `lib/data/local/encryption/encryption_service.dart:116`
OWASP 2023 recomienda 600,000+ iteraciones para SHA-256. 100k es aceptable para mobile pero por debajo de recomendación actual.
**Fix:** Subir a 210,000+ con estrategia de migración gradual.

### M3. API keys visibles en widget tree
**Archivo:** `lib/presentation/screens/settings/api_keys_screen.dart:266-274`
Cuando el toggle muestra la key, queda renderizada en el widget tree. Screenshot de app switcher (iOS/Android) la capturaría.
**Fix:** Auto-ocultar al perder foco o usar `ObscuringSecureText`.

### M4. Missing `currency_used` en TopUpRequest
**Archivo:** Migración `007_topup_requests.sql` define `currency_used VARCHAR(5) DEFAULT 'Bs'` pero `TopUpRequest` no tiene ese campo.
**Fix:** Agregar campo a la entidad o remover de la migración.

### M5. `teachers` nullability mismatch: entity vs Isar
**Archivo:** `Activity` (domain): `List<String>` non-null. `ActivityLocal` (Isar): `List<String>?` nullable. Funciona por null-coalescing pero los tipos deberían coincidir.

### M6. Dead null-check en `generateReport()`
**Archivo:** `lib/data/cloud/supabase/supabase_activity_repository.dart:178`
`if (a.teachers != null)` sobre campo non-nullable. Código muerto.

### M7. Duplicate deployment guide
**Archivo:** `docs/deploy/deployment_guide.md` + `docs/deploy/deployment-guide.md`

---

## 🟢 Low

### L1. Cero tests
No existe directorio `test/`. `flutter_test`, `mocktail`, e `integration_test` declarados pero nunca usados.

### L2. Sin CI/CD
No existe `.github/workflows/`.

### L3. Sin README
No hay README.md en raíz del proyecto.

### L4. StripeClient vacío registrado en DI
`lib/data/cloud/api/stripe_client.dart` — clase vacía, `injection_container.dart:81` la registra.

### L5. Assets declarados pero vacíos
`pubspec.yaml` declara `assets/images/`, `icons/`, `fonts/` — directorios vacíos, sin referencias en código.

### L6. 541 lint issues (style)
179 unbraced if bodies, 50 unsorted imports, 19 missing const, etc. Ver `dart analyze` completo.

### L7. Sync I/O en contexto async (6 ocurrencias)
`audio_recorder_service.dart`, `excel_service.dart`, `supabase_diary_repository.dart`.

### L8. Generated files excluidos de analyze
`.freezed.dart`, `.g.dart`, `.isar.g.dart` en .gitignore — correcto.

### L9. Diary sync usa bulk `syncToCloud()` en vez de per-entry
**Archivo:** `lib/data/sync/sync_engine.dart:244-265`
Cada `SyncOperation` de diario dispara `syncToCloud()` completo, no solo la entrada modificada.

---

## Análisis por Área (post-auditoría completa)

| Área | Issues | Severidad máxima | Estado |
|------|--------|-----------------|--------|
| **Sync Engine** | C4, C5, C6, C11, C12, H1, H2, H7 | 🔴 Data loss | No production-ready |
| **Encryption/Security** | C7, C9, C10, M1, M2 | 🔴 Data corruption | `changePassword` roto |
| **RAG/Privacy** | C8, H3 | 🔴 Privacy bypass | Consentimiento bypassed |
| **Entities/Models** | C3, M4, M5 | 🔴 JSON mismatch | fromJson fails on Supabase data |
| **pubspec.yaml** | C1, C2 | 🔴 Won't compile | Missing deps |
| **Type Safety** | C12, C13 | 🔴 53 type errors | 2 archivos |
| **Architecture** | — | ✅ Clean | 0 layer violations |
| **DI Container** | — | ✅ Complete | All 20+ deps registered |
| **Repository I/F** | — | ✅ Consistent | 46/46 methods match |
| **Presentation** | H6, M3, L1, L6 | 🟠 | No tests, 179 style |
| **Billing** | C4 (TopUp race), M4 | 🔴 | Shared sync bug |
| **Audio** | L7 | 🟡 | Sync I/O |
| **Supabase Backend** | C14, C15, C16, H8, H9, H10, H11, M8 | 🔴 | Fraud / data leak / double-spend |

---

## 🔴 Phase 9: Supabase Backend — Critical

### C14. Stripe webhook: firma DESHABILITADA (fraude financiero)
**Archivo:** `supabase/functions/stripe-webhook/index.ts:25-41`
`STRIPE_WEBHOOK_SECRET` y `stripe-signature` se leen pero NUNCA se verifican. Cualquiera con la URL del webhook puede hacer POST de un evento falso y acreditarse saldo ilimitado. La verificación está comentada (`stripe.webhooks.constructEventAsync`).
**Fix:** Descomentar y activar la verificación de firma de Stripe.

### C15. deepseek-proxy: race condition double-spend (TOCTOU)
**Archivo:** `supabase/functions/deepseek-proxy/index.ts:59-144`
El balance se lee (línea 59), se verifica (línea 88), se llama a DeepSeek (98-111), y se descuenta (132-144) — todo en operaciones separadas sin lock. Requests concurrentes pueden gastar más del balance disponible y dejar la cuenta en negativo.
**Fix:** Usar `SELECT ... FOR UPDATE` vía RPC o `update().gte("balance", cost).eq("id", accountId)` con verificación de que el update realmente ocurrió.

### C16. transcribe: bypass de propiedad de archivos (horizontal privilege escalation)
**Archivo:** `supabase/functions/transcribe/index.ts:66-68`
Usa SERVICE_ROLE_KEY para descargar audio de Storage. No verifica que el archivo pertenezca a `user.id`. El usuario A puede transcribir archivos de audio del usuario B pasando cualquier `audioUrl`.
**Fix:** Verificar propiedad del archivo antes de descargar, o usar el JWT del usuario (anon key) en vez de service_role para el download.

---

## 🟠 Phase 9: Supabase Backend — High

### H8. stripe-webhook: sin idempotencia (double-credit)
**Archivo:** `supabase/functions/stripe-webhook/index.ts:44-103`
Stripe retry de webhooks. Si el mismo evento se entrega dos veces, el balance se acredita dos veces. No hay check de `provider_txn_id` antes de procesar.
**Fix:** Verificar si `payment_intent` ya fue procesado antes de acreditar.

### H9. stripe-webhook: balance update + transaction no atómico
**Archivo:** `supabase/functions/stripe-webhook/index.ts:74-97`
Balance se actualiza y transacción se inserta en dos queries separados. Si uno falla y el otro no, estado inconsistente (dinero acreditado sin registro o viceversa).
**Fix:** RPC que haga ambas operaciones en una transacción PostgreSQL.

### H10. deepseek-proxy + transcribe: sin rate limiting
**Ambas funciones** — cero protección contra abuso. Un atacante puede saturar las Edge Functions con requests ilimitados, agotando el quota de Supabase y generando costos.
**Fix:** Implementar rate limiting (por user_id, IP, o token bucket).

### H11. deepseek-proxy + stripe-webhook: balance guardado como string
`.toFixed(4)` retorna string, no number. En `deepseek-proxy:137,151` y `stripe-webhook:77`. Puede causar `NaN` en operaciones futuras o coerción silenciosa.
**Fix:** `Number(newBalance.toFixed(4))`.

---

## 🟡 Phase 9: Supabase Backend — Medium

### M8. stripe-webhook: `charge.refunded` es un stub vacío
**Archivo:** `supabase/functions/stripe-webhook/index.ts:106-109`
Si un cliente disputa un cargo y Stripe hace refund, el handler no hace NADA. El usuario se queda con los créditos y el dinero. Pérdida financiera directa.
**Fix:** Implementar deducción de balance en refund.

### M9. RLS policies: storage bucket policies COMENTADAS
**Archivo:** `supabase/migrations/006_rls_policies.sql:371-400`
Las políticas de Storage para `diary_audio` están comentadas. Si el bucket se crea sin políticas, los archivos de audio son accesibles sin autenticación.
**Fix:** Ejecutar las políticas de storage como migración (no comentario).

### M10. Schema: `top_up_requests` sin RLS policies
**Archivo:** `supabase/migrations/007_topup_requests.sql` — no tiene `ALTER TABLE ... ENABLE ROW LEVEL SECURITY` ni `CREATE POLICY`. La tabla existe pero no está en `006_rls_policies.sql`.
**Fix:** Agregar RLS para `top_up_requests` y `exchange_rates`.

### M11. Gaps menores en RLS
- `diary_templates`: solo SELECT policy, sin INSERT/UPDATE/DELETE
- `billing_accounts`: solo SELECT policy, sin UPDATE (la Edge Function usa service_role, pero sin UPDATE policy no se puede desde el cliente)
- `billing_transactions`: solo SELECT policy
- `pricing_config`: solo SELECT (read-only, correcto para clientes)
- `chunked_content`: solo SELECT + INSERT, sin DELETE ni UPDATE (los chunks huérfanos no se pueden limpiar desde el cliente)

---

## Resumen Final — Análisis por Área

| Área | Issues | Severidad máxima | Estado |
|------|--------|-----------------|--------|
| **Sync Engine** | C4, C5, C6, C11, C12, H1, H2, H7 | 🔴 Data loss | No production-ready |
| **Encryption/Security** | C7, C9, C10, M1, M2 | 🔴 Data corruption | `changePassword` roto |
| **RAG/Privacy** | C8, H3 | 🔴 Privacy bypass | Consentimiento bypassed |
| **Entities/Models** | C3, M4, M5 | 🔴 JSON mismatch | fromJson fails on Supabase data |
| **pubspec.yaml** | C1, C2 | 🔴 Won't compile | Missing deps |
| **Type Safety** | C12, C13 | 🔴 53 type errors | 2 archivos |
| **Stripe Webhook** | C14, H8, H9, H11, M8 | 🔴 Fin. fraud | Firma deshabilitada |
| **DeepSeek Proxy** | C15, H10, H11 | 🔴 Double-spend | TOCTOU race |
| **Transcribe** | C16, H10 | 🔴 Privacy leak | Ownership bypass |
| **RLS Policies** | M9, M10, M11 | 🟡 Gaps | Storage + top_up sin RLS |
| **Architecture** | — | ✅ Clean | 0 layer violations |
| **DI Container** | — | ✅ Complete | All 20+ deps registered |
| **Repository I/F** | — | ✅ Consistent | 46/46 methods match |
| **Presentation** | H6, M3, L1, L6 | 🟠 | No tests, 179 style |
| **Audio** | L7 | 🟡 | Sync I/O |
