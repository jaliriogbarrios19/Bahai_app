# Tasks — LLM Migration

## 1. Config y provider central
- **Status:** done
- `app_config.dart`: reemplazar DeepSeek config por OpenRouter + Mistral/Qwen pricing
- `app_constants.dart`: `providerDeepSeek` → `providerOpenRouter`

## 2. Renombrar cliente
- **Status:** done
- Crear `lib/data/cloud/api/llm_provider.dart` (nuevo)
- Clase: `DeepSeekClient` → `LlmProvider`
- Response: `DeepSeekResponse` → `LlmResponse`
- Exception: `DeepSeekException` → `LlmException`
- `calculateCost()` genérico (por modelo)
- Eliminar `deepseek_client.dart`

## 3. Actualizar DI
- **Status:** done
- `injection_container.dart`: import + `LlmProvider` registration

## 4. Actualizar providers y screens
- **Status:** done
- `chat_providers.dart`: imports, functionUrl (`llm-proxy`), model default, cost calculation, error message
- `chat_screen.dart`: modelo toggle "Mistral"↔"Qwen"
- `api_keys_screen.dart`: texto "OpenRouter"
- `onboarding_screen.dart`: texto "Mistral AI"
- `settings_screen.dart`: texto "OpenRouter"
- `rag_service.dart`: comentario

## 5. Edge Function
- **Status:** done
- Renombrar `deepseek-proxy/` → `llm-proxy/`
- Reemplazar código: OpenRouter API, Mistral/Qwen pricing, atomic deduction preservada
- `OPENROUTER_API_KEY` en vez de `DEEPSEEK_API_KEY`

## 6. Base de datos
- **Status:** done
- `004_ai_billing.sql`: seed pricing Mistral + Qwen
- Default model en `ai_chat_sessions`: `mistral-small-3.1-24b-instruct-2503`

## 7. Limpieza
- **Status:** done
- Eliminar `stripe-webhook/` (no se usa, firma deshabilitada)

## 8. Verificación
- **Status:** done
- `dart analyze`: 0 errores

## 9. Deploy (pendiente)
- **Status:** todo
- Configurar `OPENROUTER_API_KEY` en Supabase Edge Function secrets
- Hacer deploy de `llm-proxy` a Supabase
- Verificar que el chat funcione con Mistral en modo billed
