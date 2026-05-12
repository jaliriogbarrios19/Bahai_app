# Summary — Auditoría de Proyecto bahai_app

> Actualizado: 2026-05-11 — Auditoría completada + fixes aplicados + migración LLM.

## Completed
- Auditoría 10 fases completada: 36 hallazgos (16C + 11H + 8M + 9L)
- 10 fixes aplicados (ver tasks.md sección "Post-Auditoría")
- Migración DeepSeek → OpenRouter + Mistral Small 3.1 24B (ver `docs/workflows/llm-migration/`)
- `dart analyze`: **0 errores**, 409 info (solo style)
- `analysis_options.yaml` creado con reglas estrictas

## Fixed (esta sesión)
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

## Pendientes para próxima sesión

| # | Tarea | Prioridad |
|---|-------|-----------|
| P1 | Crear rama `develop` | 🔴 |
| P2 | Fix RAG consent bypass (`indexDiaryEntries` no verifica `indexing_consent`) | 🔴 |
| P3 | Activar RLS storage policies (descomentar `006_rls_policies.sql`) | 🟠 |
| P4 | Agregar RLS para `top_up_requests` + `exchange_rates` | 🟠 |
| P5 | Configurar `OPENROUTER_API_KEY` en Supabase | 🟠 |
| P6 | Escribir tests unitarios (sync engine + encryption) | 🟡 |
| P7 | Subir PBKDF2 de 100k → 210k+ iteraciones | 🟢 |

## Workflows activos
- `docs/workflows/project-audit/` — Auditoría: spec ✓, plan ✓, tasks ✓, findings ✓, summary ✓
- `docs/workflows/llm-migration/` — Migración LLM: spec ✓, plan ✓, tasks ✓, summary ✓

## Relevant Files
- `docs/workflows/project-audit/tasks.md` — 30 tareas + 10 fixes con status
- `docs/workflows/project-audit/findings.md` — 36 hallazgos documentados
- `docs/workflows/llm-migration/summary.md` — Estado de la migración
- `analysis_options.yaml` — lint config
- `lib/core/config/app_config.dart` — OpenRouter + Mistral config
- `lib/data/cloud/api/llm_provider.dart` — Provider genérico
- `lib/data/sync/sync_engine.dart` — Conflicto bidireccional
- `lib/data/local/encryption/encryption_service.dart` — changePassword con reEncrypt
- `supabase/functions/llm-proxy/index.ts` — Edge Function OpenRouter
- `supabase/functions/transcribe/index.ts` — File ownership check
