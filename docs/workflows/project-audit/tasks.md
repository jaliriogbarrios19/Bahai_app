# Tasks — Auditoría de Proyecto

> Actualizado: 2026-05-11 — Auditoría completada, fixes aplicados.

## Fase 1: Infraestructura y Tooling ✅

### 1.1 Crear analysis_options.yaml
- **Status:** done
- `analysis_options.yaml` creado con `strict-casts/inference/raw-types`, 50+ reglas
- `dart analyze` ejecutado: 541 issues iniciales

### 1.2 Auditoría de pubspec.yaml
- **Status:** done
- Encontrado: `path_provider` usado en 5 archivos pero no declarado
- Encontrado: `freezed_annotation` usado en 6 entidades pero no declarado
- Encontrado: `json_annotation` falta como dependencia explícita
- **Fix aplicado**: los 3 agregados a `dependencies`

### 1.3 Auditoría de assets
- **Status:** done
- `assets/images/`, `icons/`, `fonts/` existen vacíos, sin referencias en código
- **Fix aplicado**: declaración removida de `pubspec.yaml`

### 1.4 Auditoría de .gitignore
- **Status:** done
- Correcto: `.env`, `*.freezed.dart`, `*.g.dart`, `*.isar.g.dart` ignorados
- Sin problemas

---

## Fase 2: Arquitectura y Dependencias ✅

### 2.1 Verificación de capas (Clean Architecture)
- **Status:** done
- 76 archivos chequeados — **0 violaciones**

### 2.2 Auditoría de DI container
- **Status:** done
- 20+ dependencias registradas, todas correctas
- **Fix aplicado**: `DeepSeekClient` → `LlmProvider` (migración OpenRouter)

### 2.3 Consistencia repository ↔ implementation
- **Status:** done
- 46/46 métodos coinciden entre interfaces y Supabase implementations

---

## Fase 3: Capa de Dominio ✅

### 3.1 Validación de entidades
- **Status:** done
- **Fix aplicado**: `@JsonKey(name: 'snake_case')` en TODOS los campos multi-palabra de las 6 entidades + subclases (~80 campos)
- **Fix aplicado**: `currencyUsed` agregado a `TopUpRequest`

### 3.2 Inmutabilidad
- **Status:** done
- Freezed `copyWith` correcto, `DeepCollectionEquality` en `==`/`hashCode`

### 3.3 Coincidencia de campos con DB
- **Status:** done
- Type mismatches documentados (teachers nullable vs non-null, encryptionIv/Tag)

---

## Fase 4: Sync Engine ✅

### 4.1 Conflict resolution audit
- **Status:** done
- Encontrado: LWW usa client-clock (no server clock)
- Encontrado: cloud-wins sobreescribe local silenciosamente
- Encontrado: `updatedAt` nunca se actualiza en modificaciones locales
- **Fix aplicado**: conflicto bidireccional (verifica `syncStatus` antes de overwrite)
- **Fix aplicado**: `_toLocal()` → `updatedAt ?? DateTime.now()`

### 4.2 Retry logic audit
- **Status:** done
- Encontrado: `_scheduleRetry` cancela timer anterior (solo último op recibe retry)
- Pendiente de fix (no bloqueante para deploy)

### 4.3 Thread safety
- **Status:** done
- Boolean flag funciona en Dart single-isolate, gaps con retry timers documentados

### 4.4 Connectivity edge cases
- **Status:** done
- Pull false success documentado, pendiente de fix

---

## Fase 5: Repositorios ✅

### 5.1-5.3
- **Status:** done
- Encontrado: `_toLocal()` con campos duplicados/triplicados (copy-paste)
- **Fix aplicado**: líneas duplicadas eliminadas

---

## Fase 6: Seguridad ✅

### 6.1 Encryption pipeline
- **Status:** done
- Encontrado: `changePassword()` destruye datos (no re-encripta)
- Encontrado: `encryptionIv`/`encryptionTag` perdidos en `_toDomain()`
- **Fix aplicado**: `changePassword()` con callback `reEncrypt` + `changeDiaryPassword()` en repo
- **Fix aplicado**: `encryptionIv`/`encryptionTag` copiados en `_toDomain()`

### 6.2 API key storage
- **Status:** done — Correcto, FlutterSecureStorage

### 6.3 RAG consent
- **Status:** done
- Encontrado: `indexDiaryEntries()` hardcodea `consent_granted: true` sin verificar `indexing_consent`
- **Pendiente de fix** 🔴

---

## Fase 7: Audio, Excel, Billing ✅

### 7.1-7.3
- **Status:** done
- Encontrado: `StripeClient` vacío
- Encontrado: `stripe-webhook` firma deshabilitada
- **Fix aplicado**: `StripeClient` + `stripe-webhook` eliminados (no se usa)

---

## Fase 8: Presentación ✅

### 8.1-8.4
- **Status:** done
- Encontrado: `non_bool_condition` en `diary_list_screen.dart:66`
- Encontrado: `dynamic` sin tipo en múltiples screens
- **Fix aplicado**: tipos corregidos en diary_list_screen, excel_screen, top_up_screen

---

## Fase 9: Backend Supabase ✅

### 9.1 Schema consistency
- **Status:** done
- JSON key mismatch documentado y arreglado

### 9.2 RLS policies
- **Status:** done
- Encontrado: storage policies comentadas, top_up_requests sin RLS
- **Pendiente de fix** 🟠

### 9.3 Edge Functions
- **Status:** done
- Encontrado: deepseek-proxy TOCTOU, transcribe bypass, stripe-webhook sin firma
- **Fix aplicado**: deepseek-proxy → llm-proxy con deducción atómica
- **Fix aplicado**: transcribe con file ownership check + null apiKey guard
- **Fix aplicado**: stripe-webhook eliminado

---

## Fase 10: Consolidación ✅

### 10.1-10.3
- **Status:** done
- `findings.md` con 16C + 11H + 8M + 9L
- `summary.md` con resumen ejecutivo y plan de remediación
- `dart analyze`: 0 errores, 409 info

---

## Post-Auditoría: Fixes aplicados

| # | Fix | Archivos | Status |
|---|-----|----------|--------|
| F1 | `path_provider` + `freezed_annotation` + `json_annotation` | `pubspec.yaml` | done |
| F2 | `@JsonKey(name:)` en 6 entidades (~80 campos) | `lib/domain/entities/*.dart` | done |
| F3 | `dynamic` → tipos concretos (sync_engine, excel, deepseek, diary) | 5 archivos | done |
| F4 | `_toDomain()` encryptionIv/Tag + `_toLocal()` cleanup | `supabase_diary_repository.dart`, `supabase_activity_repository.dart` | done |
| F5 | `changePassword()` re-encrypt + `changeDiaryPassword()` | `encryption_service.dart`, `supabase_diary_repository.dart` | done |
| F6 | Sync engine conflicto bidireccional + `updatedAt ?? now` | `sync_engine.dart`, `supabase_activity_repository.dart` | done |
| F7 | `llm-proxy` Edge Function (deducción atómica) | `supabase/functions/llm-proxy/index.ts` | done |
| F8 | `transcribe` Edge Function (ownership check) | `supabase/functions/transcribe/index.ts` | done |
| F9 | `stripe-webhook` eliminado | `supabase/functions/stripe-webhook/` | done |
| F10 | DeepSeek → OpenRouter + Mistral | 12 archivos (ver `docs/workflows/llm-migration/`) | done |

---

## Pendientes para próxima sesión

| # | Tarea | Prioridad | Workflow |
|---|-------|-----------|----------|
| P1 | Crear rama `develop` | 🔴 | — |
| P2 | ✅ Fix RAG consent bypass (`indexDiaryEntries`) | 🔴 | audit |
| P3 | ✅ Activar RLS storage policies (descomentar `006_rls_policies.sql`) | 🟠 | audit |
| P4 | ✅ Agregar RLS para `top_up_requests` + `exchange_rates` | 🟠 | audit |
| P5 | ✅ Actualizar env var: `DEEPSEEK_API_KEY` → `OPENROUTER_API_KEY` | 🟠 | llm-migration |
| P6 | Escribir tests unitarios (sync engine + encryption) | 🟡 | nuevo workflow |
| P7 | ✅ Subir PBKDF2 de 100k → 210k+ iteraciones | 🟢 | audit |
| P8 | Agregar botones de volver atrás en todas las pantallas | 🟢 | UI |
