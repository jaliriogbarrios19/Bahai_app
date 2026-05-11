# Guía de Administrador — Servicio Bahá'í

## Primeros Pasos

### 1. Iniciar Sesión
1. Abrí la app Servicio Bahá'í
2. Ingresá tu correo y contraseña
3. Si no tenés cuenta, registrate con tu nombre, correo y contraseña

### 2. Crear una Agrupación
1. Después del onboarding, tocá "Seleccionar Agrupación" en la barra superior
2. Tocá "Crear Agrupación"
3. Poné el nombre (ej: "Comunidad Bahá'í de Palermo")
4. Descripción opcional
5. La agrupación se crea y vos quedás como admin automáticamente

### 3. Configurar Sectores y Ciclos
1. Ve al panel Admin (icono de escudo en la barra inferior)
2. Tocá "Sectores y Ciclos"
3. En la pestaña Sectores, creá uno por cada zona (Norte, Sur, etc.)
4. En la pestaña Ciclos, creá los ciclos de actividad con fechas de inicio/fin

## Gestión de Miembros

### Invitar Miembros
1. En Admin → Miembros
2. Tocá el botón de persona (+) en la barra superior
3. Ingresá el correo del miembro y seleccioná su rol:
   - **Admin**: control total de la agrupación
   - **Coordinador**: puede editar actividades y ver reportes
   - **Miembro**: registra actividades y usa el diario

### Editar Roles y Permisos
1. En la lista de miembros, tocá un miembro
2. Cambiá el rol o activá/desactivá permisos específicos:
   - Editar actividades
   - Ver reportes
   - Gestionar miembros
   - Exportar datos
3. Guardá los cambios

### Código de Invitación
- Cada agrupación tiene un código único
- Compartilo con nuevos miembros para que se unan desde "Unirse con Código"
- Como admin podés regenerarlo desde la configuración de la agrupación

## Verificar Recargas (Pagos)

Cuando un usuario recarga saldo para usar el Chat IA:
1. Ve a Admin → Verificar Recargas
2. Ves todas las solicitudes pendientes
3. Revisá los datos de la transferencia:
   - **Bancario**: banco, número de referencia, monto en Bs
   - **USDT**: wallet, TXID, monto
4. Verificá contra tu cuenta bancaria o el explorador de blockchain
5. Tocá **Aprobar** (se acredita automáticamente) o **Rechazar** (con motivo)

### Configurar Tasa de Cambio (Admin Global)
- Para que el sistema calcule Bs → USD, necesitás configurar la tasa en Supabase
- Insertá un registro en la tabla `exchange_rates` con la tasa actual

## Reportes

### Ver Estadísticas
1. Admin → Reportes
2. Filtra por Sector o Ciclo con los dropdowns
3. Ves:
   - Total de actividades y hogares
   - Bahá'ís y simpatizantes contactados
   - Campañas de expansión y oraciones
   - Maestros únicos

### Exportar
- Tocá el botón de descarga en la barra superior para guardar como CSV

## Excel .xlsx (Plan B Offline)

Si la app falla o necesitan registrar sin conexión:
1. Admin → Excel .xlsx
2. **Descargar Template**: genera un archivo Excel con los sectores/ciclos pre-llenados
3. El coordinador llena el template en cualquier computadora con Excel
4. **Importar desde .xlsx**: cuando la app funciona, seleccioná el archivo y se crean las actividades automáticamente

## Consejos

- **Respaldá el template Excel** periódicamente como copia de seguridad
- **Verificá las recargas** al menos una vez al día
- **Mantené actualizados** los sectores y ciclos para que los miembros vean opciones correctas
- El **diario de cada usuario es privado** — ni los admins pueden verlo
- La **tasa de cambio Bs/USD** debe actualizarse cuando cambie significativamente
