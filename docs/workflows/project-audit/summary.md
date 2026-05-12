# Summary — Auditoría de Proyecto bahai_app

> Actualizado: 2026-05-12 — Auditoría completada + 14 fixes aplicados + migración LLM + deploy Supabase.

## Completed
- Auditoría 10 fases completada: 36 hallazgos (16C + 11H + 8M + 9L)
- 14 fixes aplicados (10 originales + 4 nuevos)
- Migración DeepSeek → OpenRouter + Mistral Small 3.1 24B (ver `docs/workflows/llm-migration/`)
- Deploy completo a Supabase: 8 migraciones + 2 Edge Functions + secrets
- App corriendo en Windows (Flutter 3.41.9 directo, sin Puro)
- `dart analyze`: **0 errores**, 409 info (solo style)
- `analysis_options.yaml` creado con reglas estrictas

## Fixed (sesión anterior — 2026-05-11)
1. ✅ `path_provider` + `freezed_annotation` + `json_annotation` en pubspec.yaml
2. ✅ `@JsonKey(name: 'snake_case')` en las 6 entidades (~80 campos)
3. ✅ `dynamic` → tipos concretos (sync_engine, excel, deepseek, diary, top_up)
4. ✅ `changePassword()` re-encripta entradas antes de commit (callback + `changeDiaryPassword`)
5. ✅ Sync engine: conflicto bidireccional + `updatedAt ?? DateTime.now()`
6. ✅ `_toDomain()` copia `encryptionIv`/`encryptionTag`
7. ✅ `_toLocal()` limpiado (duplicados eliminados)
8. ✅ `llm-proxy`: deducción atómica con `.gte("balance", cost)`
9. ✅ `transcribe`: file ownership check + null apiKey guard
10. ✅ `stripe-webhook`: eliminado (no se usa)

## Fixed (esta sesión — 2026-05-12)
11. ✅ `uuid_generate_v4()` → `extensions.gen_random_uuid()` en 8 migraciones (Supabase no expone la función sin schema)
12. ✅ `gen_random_bytes()` → `extensions.gen_random_bytes()` (ídem)
13. ✅ RAG consent bypass: `indexDiaryEntries()` ahora verifica `indexing_consent` antes de indexar
14. ✅ Storage RLS: bucket `diary_audio` + políticas de acceso por usuario
15. ✅ RLS para `top_up_requests` + `exchange_rates`
16. ✅ PBKDF2: 100k → 210k iteraciones
17. ✅ RLS recursión infinita en `grouping_members` y `groupings` (políticas reescritas)
18. ✅ `createGrouping()` auto-agrega al creador como admin
19. ✅ `getUserGroupings()` fix: key `groupings` (no `grouping`) + null safety
20. ✅ Botones de volver atrás en 14 pantallas
21. ✅ Labels corregidos en Reportes: "Oraciones realizadas" → "Devocionales realizadas en las visitas"

## Deploy Supabase
- 8 migraciones SQL aplicadas (001 a 008)
- Edge Functions: `llm-proxy` + `transcribe` deployadas
- Secrets: `OPENROUTER_API_KEY` configurado
- Storage: bucket `diary_audio` creado con RLS

## Configuración local
- Flutter 3.41.9 en `C:\Users\Usuario\flutter_3.41.9` (directo, sin Puro)
- VS Build Tools 2026 + ATL symlink (14.39 → 14.51)
- Script: `run_windows.bat` + acceso directo en escritorio
- `flutter_secure_storage` actualizado a 10.2.0

## Pendientes para próxima sesión

| # | Tarea | Prioridad |
|---|-------|-----------|
| P1 | Crear rama `develop` | 🔴 |
| P6 | Escribir tests unitarios (sync engine + encryption) | 🟡 |

## Workflows activos
- `docs/workflows/project-audit/` — Auditoría: spec ✓, plan ✓, tasks ✓, findings ✓, summary ✓
- `docs/workflows/llm-migration/` — Migración LLM: spec ✓, plan ✓, tasks ✓, summary ✓

## Relevant Files
- `docs/workflows/project-audit/tasks.md` — 30 tareas + 10 fixes + 11 nuevos fixes
- `docs/workflows/project-audit/findings.md` — 36 hallazgos documentados
- `docs/workflows/llm-migration/summary.md` — Estado de la migración
- `analysis_options.yaml` — lint config
- `lib/core/config/app_config.dart` — OpenRouter + Mistral config
- `lib/data/cloud/api/llm_provider.dart` — Provider genérico
- `lib/data/sync/sync_engine.dart` — Conflicto bidireccional
- `lib/data/local/encryption/encryption_service.dart` — PBKDF2 210k + changePassword
- `lib/data/ai/rag_service.dart` — RAG consent verification
- `lib/data/cloud/supabase/supabase_grouping_repository.dart` — Auto-join admin + key fix
- `supabase/migrations/006_rls_policies.sql` — RLS fixes + storage policies
- `supabase/functions/llm-proxy/index.ts` — Edge Function OpenRouter
- `run_windows.bat` — Script de lanzamiento local
