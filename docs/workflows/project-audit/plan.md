# Plan de Auditoría — Bahá'í Community App

## Enfoque

La auditoría se ejecuta en **8 fases secuenciales**, cada una produciendo hallazgos categorizados por severidad:

| Nivel | Significado |
|-------|------------|
| 🔴 Critical | Bloquea deploy — rompe funcionalidad, expone datos, corrompe estado |
| 🟠 High | Riesgo alto de bugs en producción |
| 🟡 Medium | Deuda técnica que degrada mantenibilidad |
| 🟢 Low | Cosmético, mejora opcional |

## Fases

### Fase 1: Infraestructura y tooling
- Crear `analysis_options.yaml` con reglas estrictas
- Ejecutar `dart analyze` y documentar todos los warnings/errors
- Revisar que `pubspec.yaml` sea consistente (deps usadas vs declaradas, versiones)
- Validar que los assets declarados existan (fonts/, icons/, images/)
- Revisar `.gitignore` por secretos expuestos

### Fase 2: Arquitectura y dependencias
- Verificar que cada capa solo depende de capas internas o inferiores (Clean Architecture)
- Revisar inyección de dependencias (`injection_container.dart`) — todas las dependencias registradas?
- Verificar que las interfaces de repositorio (domain) coincidan con sus implementaciones (data)
- Detectar dependencias circulares o imports cruzados

### Fase 3: Capa de dominio (domain/)
- Validar que todas las entidades Freezed tengan `fromJson`/`toJson` + `copyWith`
- Revisar campos nulleables — alguno debería ser requerido?
- Verificar que los defaults de entidades coincidan con los defaults de la DB (Isar + Supabase)
- Revisar que `Activity.teachers` y `Activity.customData` (List/Map con defaults) no generen mutaciones compartidas

### Fase 4: Capa de datos (data/)
- **Sync Engine** — Revisar:
  - Conflict resolution (last-write-wins): ¿qué pasa si dos dispositivos editan en paralelo?
  - Retry con exponential backoff: ¿máximo de reintentos? ¿qué pasa después de agotarlos?
  - `_computeHash()`: ¿campos incluidos? ¿determinístico?
  - Orden de operaciones en `synchronize()`: ¿pull antes de push?
  - Thread safety: ¿se puede llamar sync mientras otra sync está corriendo?
- **Repositorios Supabase** — Revisar:
  - Manejo de errores de red (timeouts, 4xx, 5xx)
  - Rollback en operaciones compuestas (ej: crear grouping + insertar miembro admin)
  - Validación de permisos antes de escribir (además de RLS)
- **Encryption** — Revisar:
  - Flujo de derivación de clave (PBKDF2 → AES-256-GCM)
  - ¿Qué pasa si el usuario pierde la password?
  - ¿El IV es único por operación? (debe serlo)
  - ¿Se valida el auth tag antes de desencriptar?
- **RAG Service** — Revisar:
  - ¿Qué pasa si la embedding generation falla?
  - Consentimiento respetado en `searchSimilar`?
  - `chunkOverlapTokens`: ¿el overlap es correcto?
- **Audio** — Revisar:
  - Permisos de micrófono no concedidos
  - Archivo de audio corrupto o vacío
  - Timeout de transcripción
  - Provider de transcripción no configurado (API key faltante)
- **Billing** — Revisar:
  - Race conditions en top-up (aprobar dos veces)
  - Cálculo de costo en DeepSeek proxy vs cliente
  - StripeClient vacío — ¿se necesita siquiera para el mercado venezolano?
- **Excel** — Revisar:
  - Headers de importación: validación estricta
  - Tipos de datos en celdas (fecha como string vs DateTime)
  - Archivos corruptos o vacíos
  - Encoding (UTF-8 vs Latin-1 para nombres con tildes)

### Fase 5: Capa de presentación (presentation/)
- Revisar todos los providers Riverpod por:
  - Error states (¿qué muestra el UI cuando falla un FutureProvider?)
  - Loading states (¿hay indicadores visibles?)
  - Empty states (¿mensaje apropiado cuando no hay datos?)
- Revisar GoRouter:
  - Redirecciones de auth (¿usuario no autenticado → login?)
  - Deep links y rutas inválidas
  - Navegación hacia atrás después de logout
- Revisar forms:
  - Validación de campos obligatorios
  - Teclado numérico para campos numéricos
  - Formulario de actividad con template dinámico: ¿validación de campos requeridos del template?
- Revisar UI edge cases:
  - Rotación de pantalla
  - Textos largos que desbordan
  - Modo oscuro en todos los screens
  - Accesibilidad básica (contraste, tamaños de touch target)

### Fase 6: Backend (Supabase)
- Revisar migraciones SQL:
  - Consistencia entre esquemas Isar (local) y columnas Supabase (cloud)
  - Índices faltantes en columnas frecuentemente consultadas
  - Constraints de foreign key
- Revisar RLS policies:
  - ¿Todas las tablas tienen políticas?
  - ¿Las políticas de insert/update/delete son suficientemente restrictivas?
- Revisar Edge Functions:
  - Manejo de errores (¿retornan status codes correctos?)
  - Rate limiting (¿hay?)
  - Logging (¿qué se loguea? ¿se filtra información sensible?)

### Fase 7: Documentación y DX
- Verificar duplicados (deployment_guide.md vs deployment-guide.md)
- Revisar que las guías de admin/member reflejen la UI actual
- Verificar que el deploy guide tenga todos los pasos necesarios
- Confirmar que los comandos de build (build_runner) funcionen desde cero

### Fase 8: Reporte consolidado
- Compilar todos los hallazgos en un solo documento
- Categorizar por severidad y fase
- Incluir recomendaciones concretas de remediación
- Priorizar orden de fix

## Outputs
- `docs/workflows/project-audit/findings.md` — reporte completo de hallazgos
- `analysis_options.yaml` — reglas de lint configuradas
- `docs/workflows/project-audit/summary.md` — resumen ejecutivo y plan de remediación
