# Plan — LLM Migration

## Arquitectura objetivo

```
Cliente Dart                    Edge Function (Supabase)         API Externa
─────────────                   ─────────────────────────        ────────────
LlmProvider ─── BYO-API ──────> OpenRouter API ────────────────> Mistral/Qwen
     │
     └── billed mode ─────────> llm-proxy/index.ts ───────────> OpenRouter API
                                      │
                                      ├── Auth (JWT)
                                      ├── Balance check
                                      ├── Atomic deduction (.gte)
                                      └── Pricing (Mistral/Qwen)
```

## Cambios por capa

### Domain (sin cambios)
- Entidades sin modificar (no dependen del provider)

### Data
- `deepseek_client.dart` → `llm_provider.dart`:
  - `DeepSeekClient` → `LlmProvider`
  - `DeepSeekResponse` → `LlmResponse` (OpenAI-compatible)
  - `DeepSeekException` → `LlmException`
  - `calculateCost()` ahora genérico por modelo
- `rag_service.dart`: comentario actualizado

### Core
- `app_config.dart`: DeepSeek config → OpenRouter + Mistral/pricing
- `app_constants.dart`: `providerDeepSeek` → `providerOpenRouter`
- `injection_container.dart`: `LlmProvider` registration

### Presentation
- `chat_providers.dart`: imports, functionUrl, model default
- `chat_screen.dart`: modelo toggle "Mistral"/"Qwen"
- `api_keys_screen.dart`: texto "OpenRouter"
- `onboarding_screen.dart`: texto "Mistral AI"
- `settings_screen.dart`: texto "OpenRouter"

### Supabase
- Edge Function: `deepseek-proxy/` → `llm-proxy/`
  - `DEEPSEEK_API_URL` → `OPENROUTER_API_URL`
  - `DEEPSEEK_API_KEY` → `OPENROUTER_API_KEY`
  - Pricing: Mistral + Qwen
  - Atomic deduction preservado
- Migration: `004_ai_billing.sql` seed actualizado
- `stripe-webhook/`: eliminado

## Riesgos
- **Embeddings**: OpenRouter tiene pocos modelos de embedding nativos. Se mantiene vía Edge Function.
- **API key**: Hay que crear `OPENROUTER_API_KEY` en Supabase antes de deploy.
- **Formato respuesta**: OpenRouter usa OpenAI-compatible → mismo `fromJson` funciona.
