# LLM Migration — DeepSeek → OpenRouter + Mistral

## Problema
DeepSeek está sobredimensionado para una app de diario comunitario con RAG. Se necesita un modelo más económico, con mejor soporte multilingüe (español), y sin baggage geopolítico (DeepSeek es chino, la app es para Venezuela).

## Objetivo
Migrar el proveedor de LLM de DeepSeek API a OpenRouter usando Mistral Small 3.1 24B como modelo principal y Qwen 2.5 14B como fallback.

## Scope
- Renombrar `DeepSeekClient` → `LlmProvider` genérico
- Cambiar endpoint a `https://openrouter.ai/api/v1/chat/completions`
- Renombrar Edge Function `deepseek-proxy` → `llm-proxy`
- Actualizar pricing (Mistral: $0.10/1M input, $0.30/1M output)
- Actualizar UI (model selector, textos, onboarding)
- Mantener compatibilidad con formato OpenAI (OpenRouter lo usa)
- Mantener RAG y embeddings vía Edge Function

## Acceptance Criteria
- [x] `dart analyze`: 0 errores
- [x] `LlmProvider` reemplaza `DeepSeekClient` en todos los archivos
- [x] Edge Function `llm-proxy` usa OpenRouter + Mistral
- [x] DB seed pricing actualizado (Mistral + Qwen)
- [x] UI refleja "Mistral" / "Qwen" en vez de "Flash" / "Pro"
- [x] `stripe-webhook` eliminado
- [ ] Variable de entorno `OPENROUTER_API_KEY` configurada en Supabase
