# Summary — LLM Migration

## Completed
Migración completa de DeepSeek a OpenRouter con Mistral Small 3.1 24B como modelo default.

## Changes
- **12 archivos modificados** + 2 archivos creados + 1 directorio eliminado
- `DeepSeekClient` → `LlmProvider` (genérico, OpenRouter)
- `deepseek-proxy` → `llm-proxy` (Edge Function)
- `stripe-webhook` eliminado
- `dart analyze`: 0 errores

## Pricing
| Modelo | Input $/1M | Output $/1M |
|--------|------------|-------------|
| Mistral Small 3.1 24B (default) | $0.10 | $0.30 |
| Qwen 2.5 14B (fallback) | $0.10 | $0.15 |

## Pendiente para deploy
- Configurar `OPENROUTER_API_KEY` en Supabase Edge Function secrets
- Hacer deploy de `llm-proxy` a Supabase

## Relevant Files
- `lib/data/cloud/api/llm_provider.dart` — nuevo provider
- `lib/core/config/app_config.dart` — OpenRouter + Mistral config
- `supabase/functions/llm-proxy/index.ts` — Edge Function
- `supabase/migrations/004_ai_billing.sql` — seed pricing
