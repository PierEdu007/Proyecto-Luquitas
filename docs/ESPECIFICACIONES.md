# Luquitas — Especificaciones funcionales de la app

| Campo | Detalle |
|---|---|
| **Nombre de la app** | Luquitas |
| **Tagline propuesto** | Cada sol, bajo control. |
| **Versión de este documento** | 1.1 — 13 de diciembre de 2026 (decisiones de §16 cerradas) |
| **Estado** | Especificación aprobada v1.1, sin decisiones pendientes. **Aún sin código.** |
| **Plataforma** | Android (APK instalable en el celular) |
| **Usuario** | Único, uso personal |
| **Modo de operación** | Offline-first: todo funciona sin internet, excepto las funciones de IA |

---

## 1. Visión general

Luquitas es una app personal de gestión de dinero para Android que permite registrar ingresos y gastos por categoría, visualizarlos en un dashboard tipo BI, exportarlos a Excel/CSV/PDF y procesar capturas de pantalla (bancos, Yape, Plin, tarjetas, pagos, etc.) con un agente de IA que extrae los datos del gasto y genera resúmenes de la gestión financiera.

La premisa central del producto:

1. **Sin internet, la app funciona completa** (registro, dashboard, exportación, historial).
2. **La IA solo funciona con internet**, y solo cuando el usuario lo solicita explícitamente.
3. **Los datos viven en el celular**: base de datos local, sin cuenta de usuario, sin servidor propio, sin nube.
4. **La IA nunca guarda un gasto automáticamente**: siempre pide confirmación y edición humana antes de registrar.

---

## 2. Identidad visual y assets

| Asset | Detalle |
|---|---|
| Logo maestro | `assets/branding/logo-master.png`, 1254 × 1254 px (copia de trabajo en `assets/logo.png`) |
| Contenido del logo | Billetera marrón con billetes verdes, monedas doradas con símbolo `$`, gráfico de barras ascendente con flecha, fondo verde con esquinas redondeadas y texto "Luquitas" en blanco con línea dorada |
| Colores de marca derivados del logo | Verde oscuro (fondo principal), verde claro (acentos/crecimiento), dorado (acentos), marrón (elemento ilustrativo) |
| Uso previsto | Ícono del launcher de Android, pantalla inicial (splash) y encabezados de la app |

**Pendiente de producción (fase de íconos):** el PNG maestro tiene esquinas negras fuera de la forma redondeada. Para el ícono de Android habrá que generar una versión a sangre completa (cuadrada, sin esquinas negras) y sus tamaños derivados (adaptive icon para Android 8+), sin alterar el diseño.

**Referencia visual principal de pantallas:** el archivo `docs/Diseño de interfaces.txt` (maquetas HTML/Tailwind) es la referencia obligatoria de diseño. La app es Android (Flutter); se adopta únicamente el **lenguaje visual y de interacción tipo iOS** (títulos grandes, listas agrupadas, controles segmentados, switches, selector de fecha con rueda, diálogos de confirmación, transiciones de pantalla Cupertino, scroll elástico sin glow, feedback de escala al presionar botones, haptics sutiles y barra inferior translúcida con blur), nunca una app iOS. Incluye **modo oscuro** derivado de la paleta definida en ese diseño. Todo elemento nuevo que se añada seguirá ese mismo esquema.

---

## 3. Principios del producto

- **Offline-first:** ninguna función principal depende de la red. El modo avión no debe romper nada salvo la IA.
- **Privacidad por diseño:** sin analíticas, sin publicidad, sin rastreadores. Nada sale del equipo salvo (a) la imagen que el usuario decide enviar a la IA y (b) los archivos que el usuario decide exportar/compartir.
- **Confirmación humana en IA:** toda extracción de IA es una *sugerencia* editable.
- **Simplicidad personal:** un solo usuario, sin login, sin sincronización multi-dispositivo en la v1.
- **Idioma:** interfaz en español.

---

## 4. Plataforma y tecnología propuesta

| Pieza | Elección propuesta | Motivo |
|---|---|---|
| Framework | Flutter | Un solo código para generar el APK Android instalable, UI fluida |
| Base de datos local | SQLite (vía Drift) | Local, sin servidor, funciona 100 % offline |
| Gráficos | Librería de charts para Flutter (ej. `fl_chart`) | Donuts, barras y líneas nativos y offline |
| IA (visión + texto) | Google Gemini API, tier gratuito, **modelo por tarea**: capturas con `gemini-3.8-flash`, análisis/resumen con `gemini-3.5-flash-lite` (cada uno con el otro de respaldo automático) | La extracción de imágenes exige precisión; el análisis solo resume totales ya calculados, así que usa el Lite por velocidad y menor congestión. Los nombres viven en constantes de configuración (§7.1) |
| Exportación | Excel, CSV, PDF + compartir/guardar archivos | Análisis fuera de la app y respaldo legible |
| Almacenamiento seguro | Keystore de Android (vía `flutter_secure_storage`) | Guardar la API key de Gemini fuera de la base de datos y del código |
| Detección de conexión | Plugin de conectividad | Mostrar el estado de la IA según haya o no internet |

> Esta sección es la propuesta técnica del plan. Puede ajustarse antes de escribir código, sin que cambien las funcionalidades de este documento.

**Permisos Android requeridos (justificados en la app):**
- `INTERNET` — solo para las funciones de IA (Gemini).
- Cámara — para tomar la foto de una captura/pantalla.
- Fotos/archivos — para elegir una imagen de la galería.
- Notificaciones — *solo si* se activan alertas locales de presupuesto (backlog, ver §15).

---

## 5. Modelo de datos local

### 5.1 Transacción (movimiento)

| Campo | Tipo | Notas |
|---|---|---|
| `id` | Entero único | Generado localmente |
| `tipo` | Enum: `ingreso` / `gasto` / `transferencia` | Obligatorio. La transferencia es neutra: no es ingreso ni gasto (§6.7) |
| `monto` | Decimal > 0 | Siempre positivo; el signo lo da el tipo |
| `moneda` | Texto (`PEN` por defecto) | Moneda principal confirmada: **sol (PEN)**; editable por movimiento |
| `fecha` | Fecha/hora | Por defecto, hoy |
| `categoria_id` | Clave foránea anulable | Obligatoria en ingreso/gasto; `null` en transferencias (sin categoría) |
| `cuenta_id` | Clave foránea | Obligatorio. Cuenta del gasto, destino del ingreso u **origen** si es transferencia |
| `cuenta_destino_id` | Clave foránea anulable | Solo en transferencias: cuenta destino, obligatoria y **distinta** de `cuenta_id`, misma moneda |
| `comercio` / descripción | Texto libre | Ej. "Mercado", "Restaurante X", "Sueldo" |
| `nota` | Texto libre | Opcional |
| `metodo_pago` | Texto (ej. Efectivo, Yape, Tarjeta) | Opcional, libre o según cuenta |
| `regla_recurrente_id` | Clave foránea anulable | Si el movimiento fue generado por una regla recurrente (§6.10); null en registros únicos |
| `origen` | Enum: `manual` / `captura_ia` / `recurrente` | Trazabilidad de cómo se creó |
| `captura_id` | Clave foránea anulable | Foto de la que provino, si aplica |
| `created_at`, `updated_at` | Fecha/hora | Auditoría local |

### 5.2 Categoría

| Campo | Tipo | Notas |
|---|---|---|
| `id` | Entero único | |
| `nombre` | Texto | Único por tipo (ej. "Alimentación") |
| `tipo` | Enum: `ingreso` / `gasto` | Una categoría pertenece a un solo tipo |
| `icono` | Identificador de icono | Elegible al crear/editar |
| `color` | Color hex | Para gráficos y listas |
| `presupuesto_mensual` | Decimal anulable | Solo en categorías de gasto; null = sin presupuesto |
| `activa` | Booleano | Categorías archivadas no se ofrecen al registrar |

**Categorías predefinidas (confirmadas; editables/borrables):**

- *Gastos:* Alimentación, Vivienda, Transporte, Servicios básicos, Salud, Educación, Entretenimiento, Compras, Deudas, Otros.
- *Ingresos:* Sueldo, Negocio/Emprendimiento, Freelance, Pensión, Otros ingresos.
- Las **transferencias entre cuentas no usan categoría**: se identifican por su tipo y se muestran con icono de movimiento entre cuentas (§6.7).

### 5.3 Cuenta

| Campo | Tipo | Notas |
|---|---|---|
| `id` | Entero único | |
| `nombre` | Texto | Nombre genérico elegido por el usuario (ver cuentas predefinidas abajo) |
| `tipo` | Enum: efectivo / banco / billetera digital / tarjeta | informativo |
| `saldo_inicial` | Decimal | Punto de partida; el saldo se calcula (ver §9) |
| `moneda` | Texto | Por defecto, moneda principal (**PEN**) |
| `color` / `icono` | — | Identificación visual |

**Cuentas predefinidas en la primera ejecución (confirmado):** Efectivo, Yape, Plin, Banco, Tarjeta. Son nombres **genéricos**: no existe campo de entidad/banco (nada de "BCP", "Interbank", etc.) ni se necesita especificarla. El usuario puede renombrarlas, ponerles saldo inicial, archivarlas y crear cuentas adicionales genéricas si lo necesita (ej. una segunda cuenta "Banco").

### 5.4 Presupuesto

No es una tabla separada en la v1: el presupuesto vive en la categoría (`presupuesto_mensual`). El cumplimiento se calcula en tiempo real contra los gastos del mes.

### 5.5 Captura (imagen procesable por IA)

| Campo | Tipo | Notas |
|---|---|---|
| `id` | Entero único | |
| `ruta_local` | Ruta en almacenamiento privado de la app | La imagen nunca sale del equipo sin acción del usuario |
| `estado` | Enum: `pendiente` / `procesando` / `extraida` / `confirmada` / `descartada` / `error` | Flujo de la bandeja de capturas |
| `datos_extraidos` | JSON anulable | Salida de Gemini (§7.3) antes de confirmar |
| `confianza` | Decimal 0–1 anulable | Nivel de confianza reportado por la IA |
| `error_mensaje` | Texto anulable | Para reintentos informados |
| `created_at` | Fecha/hora | |

### 5.6 Análisis IA (resumen financiero guardado)

| Campo | Tipo | Notas |
|---|---|---|
| `id` | Entero único | |
| `periodo` | Rango de fechas | Mes analizado u otro rango |
| `resumen` | Texto (Markdown) | Respuesta de Gemini, legible offline una vez guardada |
| `created_at` | Fecha/hora | |

### 5.7 Configuración

| Clave | Valor por defecto | Notas |
|---|---|---|
| `moneda_principal` | `PEN` (sol) — **confirmado** | Valor por defecto de la app; se fija así en la primera ejecución |
| `categoria_default_gasto` / `ingreso` | "Otros" | Para agilizar registros y sugerencias de IA |
| Modelo de IA (solo lectura) | Capturas: `gemini-3.8-flash` · Análisis: `gemini-3.5-flash-lite` | Constantes en código (§7.1), no editables por el usuario; cada tarea usa el otro modelo como respaldo ante errores/cuota |
| API key de Gemini | — | **No** se guarda en SQLite: va al almacenamiento seguro del SO (Keystore) |

### 5.8 Regla recurrente

Define un cargo/abono que se repite (§6.10). Cada ocurrencia generada es una fila normal en Transacción con `regla_recurrente_id` apuntando aquí.

| Campo | Tipo | Notas |
|---|---|---|
| `id` | Entero único | |
| `tipo` | Enum: `ingreso` / `gasto` | Sin transferencias recurrentes en la v1 |
| `monto`, `moneda`, `categoria_id`, `cuenta_id`, `comercio`, `nota`, `metodo_pago` | Como en Transacción | Plantilla de cada ocurrencia |
| `periodicidad` | Enum: `diaria` / `semanal` / `quincenal` / `mensual` | |
| `fecha_inicio` | Fecha | Primera ocurrencia |
| `proxima_fecha` | Fecha | Siguiente ocurrencia pendiente de generar; se recalcula tras cada generación |
| `activa` | Booleano | Desactivar detiene futuras ocurrencias; el historial generado permanece |

**Regla anti-duplicados:** la combinación (`regla_recurrente_id`, fecha programada) de cada ocurrencia generada es única en Transacción.

---

## 6. Funcionalidades

### 6.1 Primera ejecución (onboarding mínimo)

- Moneda principal: **sol (PEN)**, ya fijada por defecto (confirmado).
- Crear las cuentas predefinidas Efectivo, Yape, Plin, Banco, Tarjeta (saldo inicial editable en el momento o después) y las categorías predefinidas de §5.2.
- Explicación breve, en 2–3 pantallas como máximo: qué guarda la app localmente y que la IA requiere internet y una API key propia y gratuita.
- Campo opcional para pegar la API key de Gemini (puede omitirse y agregarse después en Ajustes).

### 6.2 Dashboard BI (pantalla principal)

Todo calculado localmente, sin red. Elementos:

**KPIs del periodo (mes en curso por defecto):**
- Balance (ingresos − gastos)
- Total de ingresos y total de gastos del periodo
- Tasa de ahorro = (ingresos − gastos) / ingresos × 100 (si ingresos = 0, mostrar "—")
- Flujo neto diario promedio del periodo

**Gráficos:**
- Barras: ingresos vs. gastos por mes (últimos 6 meses como mínimo).
- Dona: distribución del gasto por categoría en el periodo.
- Línea: flujo de caja acumulado del periodo.
- Comparativa: periodo actual vs. periodo anterior (% de variación en ingresos y gastos).
- Ranking: top comercios/descripciones por monto de gasto.

**Presupuestos:**
- Lista de categorías de gasto con presupuesto: gastado vs. límite, barra de progreso y semáforo (verde < 80 %, ámbar 80–99 %, rojo ≥ 100 %).

**Cuentas:**
- Saldo actual por cuenta (Efectivo, Yape, Plin, Banco, Tarjeta) y balance total.
- Las **transferencias entre cuentas no cuentan** como ingreso ni como gasto en ningún KPI, gráfico de ingresos/gastos ni tasa de ahorro; solo mueven saldos (§6.7, §9).

**Filtros globales del dashboard:**
- Periodo: este mes, mes anterior, últimos 3 meses, personalizado (rango).
- Moneda (si hay movimientos en más de una).
- Los filtros afectan a KPIs y gráficos, no a los saldos históricos de cuentas.

### 6.3 Movimientos (historial)

- Lista cronológica (más reciente primero), agrupada por día o mes.
- Cada ítem muestra: icono/color de categoría, comercio/descripción, cuenta, fecha y monto con signo (+/−) diferenciado por tipo. Las transferencias se muestran neutras (icono ↔, "Banco → Yape") sin signo de ingreso/gasto.
- Buscador por texto (comercio, nota) y filtros por tipo (incluye Transferencias), categoría, cuenta y rango de fechas; los filtros se aplican también a la exportación.
- Indicador visual si el movimiento proviene de una captura de IA.
- Acciones: editar, eliminar (con confirmación), ver foto adjunta si existe.

### 6.4 Registro manual de movimiento

Formulario con:

- Tipo: toggle **Ingreso / Gasto / Transferencia**.
- Monto (obligatorio, > 0, teclado numérico).
- Categoría (selector con iconos; filtra por el tipo elegido). Solo para ingreso/gasto; en transferencias se oculta (no aplica).
- Cuenta (selector). En transferencias: se piden **cuenta origen** y **cuenta destino** (distintas, misma moneda); ver §6.7.
- Fecha (por defecto hoy; editable).
- Comercio/descripción y nota (opcionales).
- Método de pago (opcional).
- Guardar → el movimiento aparece al instante en historial y dashboard, sin red.

Validaciones: monto vacío o ≤ 0 bloquea el guardado con mensaje claro; categoría y cuenta siempre tienen valor por defecto preseleccionado para registrar en 2 toques.

### 6.5 Categorías

- CRUD completo: crear, editar (nombre, icono, color, tipo, presupuesto mensual), archivar/reactivar.
- Una categoría con movimientos no se borra: se archiva, para no romper el historial.
- Vista de gasto por categoría del mes (insumida por el dashboard).
- Categorías predefinidas (§5.2) en la primera ejecución.

### 6.6 Cuentas

- La app nace con las cuentas predefinidas **Efectivo, Yape, Plin, Banco, Tarjeta** (genéricas, sin entidad bancaria; §5.3).
- CRUD completo: crear, editar (nombre, tipo, saldo inicial, moneda), eliminar/archive si ya tiene movimientos (en ese caso, solo archivar).
- Saldo calculado, nunca digitado: `saldo_inicial + ingresos − gastos − transferencias_salientes + transferencias_entrantes` de esa cuenta (§9).

### 6.7 Transferencias entre cuentas propias *(confirmado: desde el día 1)*

Mover dinero entre las cuentas del usuario **no es ingreso ni gasto** (ej. Banco → Yape S/ 200, retirar efectivo del cajero, pagar la tarjeta desde el banco sin duplicar el gasto ya registrado al comprar).

- Se registra como movimiento de tipo `transferencia` con cuenta origen, cuenta destino (distinta, misma moneda), monto, fecha y nota opcional. Sin categoría.
- **Neutras para el BI:** no suman en ingresos, gastos, balance, tasa de ahorro, presupuestos ni gráficos de flujo; solo actualizan los saldos de ambas cuentas.
- En el historial se listan con icono de movimiento entre cuentas y se pueden filtrar por tipo; en la exportación aparecen como filas `transferencia` (origen/destino incluidos).
- Editables y eliminables, con el mismo efecto inverso sobre los saldos.

### 6.8 Bandeja de capturas + IA que lee la pantalla

**Ingreso de imagen:** desde la galería o tomando una foto con la cámara.

**Flujo completo:**

1. El usuario elige/toma la captura.
2. La imagen se guarda **en el equipo** y entra a la bandeja con estado `pendiente` — funciona sin internet.
3. Si hay internet y existe API key configurada, el usuario pulsa "Procesar con IA" (o la app ofrece procesar al instante si hay conexión).
4. La imagen se envía a Gemini la **categoría, comercio, fecha y tipo** propuestos, más el monto.
5. La captura pasa a `extraida` y se abre la pantalla de confirmación (§6.9).
6. Si no hay internet, la captura **queda pendiente** en la bandeja; al recuperar conexión, la app avisa y permite procesarla.
7. Si Gemini falla (cuota, imagen ilegible, error de red), queda el mensaje de error y la opción de reintentar o descartar.

**Anticaptura de errores:** la imagen se comprime/redimensiona antes del envío para cuidar el consumo de datos, manteniendo legibilidad suficiente para la IA.

### 6.9 Confirmación de extracción IA

- Muestra la captura original junto a los campos extraídos: monto, fecha, comercio, categoría sugerida y tipo, todos editables.
- Muestra el nivel de confianza de la IA cuando esté disponible.
- Botones: **Guardar movimiento** (crea la transacción con `origen = captura_ia` y enlaza la captura) o **Descartar**.
- Nada se guarda en el historial sin esta confirmación.

### 6.10 Movimientos recurrentes *(confirmado: versión simple en v1)*

- Un gasto o ingreso puede marcarse recurrente con periodicidad **diaria, semanal, quincenal o mensual** y fecha de inicio (ej. alquiler el día 1, sueldo a fin de mes). Las transferencias no son recurrentes en la v1.
- **Generación local y sin duplicados:** al abrir la app se crean automáticamente las ocurrencias vencidas hasta hoy (catch-up si no se abrió en varios días; local, sin red). Cada ocurrencia guarda la regla de origen (`regla_recurrente_id`) y la combinación regla+fecha programada es única, así nunca se genera dos veces la misma.
- Días 29–31 en meses cortos: la ocurrencia mensual cae en el último día del mes.
- Editar la regla (monto, categoría, cuenta, periodicidad) aplica **solo a las ocurrencias futuras**; borrar una ocurrencia puntual no detiene la regla; desactivarla detiene las futuras sin tocar el historial.
- Sin notificaciones/recordatorios en esta versión (ver backlog, §15).

### 6.11 Agente IA: resumen de la gestión del dinero

- Botón **"Analizar con IA"** en el dashboard (deshabilitado/aviso si no hay internet o API key).
- Entrada: **datos agregados** del periodo (totales por categoría y cuenta, comparativa con el periodo anterior, presupuestos y su cumplimiento). No se envían números de cuenta, credenciales ni textos libres innecesarios.
- Salida esperada, en español y en Markdown legible:
  1. Resumen del periodo en 2–3 líneas.
  2. Dónde se concentra el gasto (top categorías).
  3. Comparativa vs. periodo anterior.
  4. Presupuestos en riesgo o excedidos.
  5. Patrones detectados (comercios frecuentes, gastos hormiga).
  6. Máximo 3 acciones concretas de mejora.
- El análisis se **guarda localmente** con su periodo y fecha; puede releerse sin internet.
- Aviso visible: *"Análisis generado por IA. Úsalo como orientación, no como asesoría financiera profesional."*

### 6.12 Exportación de datos

Genera archivos desde los filtros vigentes del historial (o todo el historial si no hay filtros):

| Formato | Contenido |
|---|---|
| **Excel (.xlsx)** | Hojas: `Resumen` (totales del periodo), `Movimientos` (detalle completo), `Por categoría`, `Por mes` |
| **CSV** | Una fila por movimiento: fecha, tipo (`ingreso`/`gasto`/`transferencia`), monto, moneda, categoría, cuenta, cuenta destino (solo transferencias), comercio, nota, método de pago, origen. Las transferencias no suman en los totales de ingresos/gastos del Resumen |
| **PDF** | Resumen del periodo: KPIs, tabla por categoría, tabla de últimos movimientos y cumplimiento de presupuestos |

- Acciones tras generar: guardar en Descargas y/o compartir (WhatsApp, correo, etc.).
- Si no hay datos en el rango/filtros, avisar en vez de generar un archivo vacío.
- La exportación es 100 % local: funciona sin internet.

### 6.13 Ajustes

- Moneda principal: **PEN (sol)** por defecto (confirmado).
- API key de Gemini: agregar/reemplazar, **borrar**, y botón "Probar conexión" (llamada mínima para validar la clave).
- Respaldo de la clave: mostrar solo los últimos 4 caracteres (enmascarada) al volver a la pantalla.
- Categorías y cuentas (acceso directo).
- **Zona de peligro:** borrar todos los datos (con doble confirmación y advertencia de que también se borran las capturas).
- Acerca de Luquitas (versión de la app).

### 6.14 Estados sin conexión (transversal)

- La app detecta conectividad y muestra un aviso discreto: *"Sin internet: la IA no está disponible. El resto de la app funciona con normalidad."*
- Las funciones deshabilitadas sin red son solo: procesar capturas con IA y generar análisis IA.
- Ninguna pantalla principal se bloquea ni muestra errores por falta de red.

---

## 7. Especificación de la IA (Gemini)

### 7.1 Requisitos por parte del usuario

- Clave API gratuita de Google AI Studio, pegada por el usuario en Ajustes.
- Conexión a internet en el momento de procesar.
- Sin clave o sin conexión: la bandeja de capturas y el historial de análisis siguen funcionando.

**Modelo elegido (confirmado tras revisar la documentación oficial de Google):**

| Rol | Modelo | Por qué |
|---|---|---|
| **Capturas (extracción)** | `gemini-3.8-flash` | Versión estable; acepta texto + imagen; soporta salidas estructuradas (JSON); gratis en el tier Free. Es el Flash más capaz en velocidad/costo, ideal para leer capturas con precisión |
| **Análisis (resumen)** | `gemini-3.5-flash-lite` | Modelo de menor rango orientado a procesamiento simple de alto volumen: **mucho más rápido y con menos congestión**, suficiente para resumir agregados ya calculados (decisión tras probar demoras con el Flash principal solo en análisis). Respuesta limitada a 1.200 tokens y datos recortados (top categorías y presupuestos en riesgo) |
| **Respaldo automático** | El otro modelo de la pareja | Ante error de cuota/disponibilidad se reintenta una vez con el modelo de la otra tarea (extracción: Lite; análisis: Flash) |

- El nombre del modelo vive en **una sola constante de configuración** en el código: si Google deprecia un modelo (ya pasó con Gemini 2.5 Flash), cambiarlo es una línea, sin tocar pantallas.
- La disponibilidad/límites del tier gratuito se **reverifican al implementar**, porque Google los ajusta sin aviso largo.
- Advertencia de privacidad del tier gratuito: Google indica que en este tier el contenido puede usarse para mejorar sus productos. Por eso solo se envía la imagen que el usuario elige procesar y agregados numéricos del análisis (§7.2), nunca credenciales ni datos bancarios completos.

### 7.2 Privacidad de la IA

- Solo se envía lo que el usuario decide procesar: la imagen elegida o los agregados del análisis.
- La API key se guarda en el almacenamiento seguro de Android, nunca en el código ni en SQLite.
- Al pulsar "Procesar con IA" se informa de que la imagen saldrá del equipo hacia Google.

### 7.3 Extracción desde captura (visión)

**Prompt del sistema (concepto):** "Eres un extractor de datos financieros. De la imagen adjunta (comprobante, captura bancaria, Yape/Plin, tarjeta, etc.) devuelve únicamente JSON válido con esta estructura; si un dato no aparece, usa `null`: monto, fecha (AAAA-MM-DD), comercio/descripcion, categoria_sugerida (una de la lista), tipo (gasto|ingreso), confianza (0 a 1). No inventes montos."

**Respuesta esperada (ejemplo):**

```json
{
  "monto": 45.50,
  "fecha": "2026-12-13",
  "comercio": "Mercado Central",
  "categoria_sugerida": "Alimentación",
  "tipo": "gasto",
  "confianza": 0.92
}
```

**Reglas:**
- La `categoria_sugerida` viene de la lista de categorías de gasto del usuario; si ninguna encaja, sugiere "Otros" y se resalta para que el usuario la cambie.
- Fechas ambiguas se interpretan como día/mes/año (formato peruano) y quedan editables.
- Errores posibles a contemplar: imagen borrosa, monto ilegible, cuota gratuita agotada, timeout de red. Todos derivan a reintentos o registro manual, nunca a un guardado silencioso.

### 7.4 Resumen financiero (texto)

**Entrada:** agregados numéricos del periodo (§6.11) en un prompt que pide las 6 secciones listadas, en español claro, sin inventar cifras que no estén en la entrada.

**Salida:** Markdown guardado en `AnalisisIA.resumen`; se muestra con formato (títulos, listas) y puede volver a leerse offline.

---

## 8. Pantallas y navegación

Navegación inferior con 4 destinos + acción central de registro:

| # | Pantalla | Contenido principal |
|---|---|---|
| 1 | **Inicio / Dashboard** | KPIs, gráficos BI, presupuestos, saldos, botón "Analizar con IA" |
| 2 | **Movimientos** | Historial con buscador y filtros |
| 3 | **➕ (acción central)** | Hoja de opciones: "Gasto/Ingreso", "Transferencia entre cuentas" o "Subir captura" |
| 4 | **Capturas** | Bandeja de capturas pendientes/procesadas |
| 5 | **Ajustes** | Moneda, API key, categorías, cuentas, borrar datos, acerca de |

Pantallas secundarias: formulario de movimiento, confirmación de extracción IA, detalle de categoría/presupuesto, CRUD de categorías, CRUD de cuentas, historial de análisis IA (accesible desde el dashboard).

**Regla UX:** registrar un gasto manual debe tomar como máximo 3 toques (tipo preseleccionado, categoría y cuenta frecuentes arriba).

---

## 9. Cálculos y definiciones (fuente única de verdad)

| Indicador | Definición |
|---|---|
| Saldo de una cuenta | `saldo_inicial + Σ ingresos − Σ gastos − Σ transferencias_salientes + Σ transferencias_entrantes` de la cuenta, en su moneda |
| Balance del periodo | `Σ ingresos del periodo − Σ gastos del periodo` (las transferencias **no** participan) |
| Tasa de ahorro | `(Σ ingresos − Σ gastos) / Σ ingresos × 100`; "—" si Σ ingresos = 0 (las transferencias **no** participan) |
| Transferencia entre cuentas propias | Movimiento `tipo = transferencia`: resta en origen y suma en destino por el mismo monto; neutra en balance, tasa de ahorro, presupuestos y gráficos de ingreso/gasto |
| % de presupuesto usado | `gasto de la categoría en el mes / presupuesto_mensual × 100` |
| Variación vs. periodo anterior | `(actual − anterior) / anterior × 100`; "—" si anterior = 0 |
| Saldo total | Suma de saldos por cuenta **solo dentro de la moneda principal** (sin conversión en v1) |

**Multi-moneda:** la v1 no convierte monedas. Cada movimiento lleva su moneda; los totales del dashboard se calculan por moneda principal y se aclara en pantalla cuando existen movimientos en otra moneda.

---

## 10. Seguridad y privacidad

- Base de datos y fotos viven en el almacenamiento privado de la app en el equipo.
- API key de Gemini en Keystore de Android; borrable en cualquier momento desde Ajustes.
- Sin cuentas de usuario, sin login, sin servidores propios, sin publicidad ni trackers.
- Exportar/compartir siempre es una acción explícita del usuario.
- "Borrar todos los datos" elimina movimientos, capturas, análisis y la configuración (con confirmación reforzada).
- *(Backlog)* Bloqueo con PIN/huella al abrir la app.

---

## 11. Requisitos no funcionales

| Aspecto | Requisito |
|---|---|
| Offline | Todas las funciones excepto IA operan en modo avión |
| Rendimiento | Arranque y apertura del dashboard < 2 s en un gama-media actual, con miles de movimientos |
| Tamaño | APK release optimizado; objetivo < 30 MB |
| Compatibilidad | Android 8.0+ (API 26) en adelante — **confirmado**; ícono adaptativo |
| Instalación | APK firmado, instalable por sideload (origen desconocido, una sola vez) |
| Idioma | Español en toda la interfaz y reportes |
| Interacciones | Animaciones y gestos tipo iOS (diseño, no plataforma): transiciones Cupertino al cambiar de pantalla, scroll con rebote elástico, botones con escala al presionar, segmented/switch/selectores/diálogos iOS, barra inferior con blur y haptics leves |
| Apariencia | Modo claro y **modo oscuro** (selector en Ajustes: claro/oscuro/automático), tokens derivados de `docs/Diseño de interfaces.txt` |
| Integridad | Todo cálculo de KPI proviene de la misma base local; IA es solo lectura de agregados |

---

## 12. Casos borde y validaciones

- Monto `0`, vacío o negativo → error en el campo, no guarda.
- Fecha futura → permitir solo si el usuario la confirma (pagos programados).
- Categoría con movimientos → no se elimina, se archiva.
- Captura ilegible o sin monto detectable → la IA devuelve `null` y se pide registro manual.
- Sin API key → las capturas se acumulan en la bandeja con aviso para configurar la clave.
- Cuota de Gemini agotada → mensaje claro con opción de reintentar más tarde.
- Exportar sin datos → aviso, sin archivo vacío.
- Año/mes sin movimientos → dashboard en ceros con estado vacío amigable (no error).
- Transferencia con misma cuenta origen y destino, o en monedas distintas → error en el campo y no guarda (en v1 no hay conversión).
- Recurrente mensual en días 29–31 → ocurre el último día de meses cortos; nunca se duplica una ocurrencia ya generada (§6.10).

---

## 13. Fases de construcción propuestas

| Fase | Entregable | Criterio de aceptación |
|---|---|---|
| 1. Núcleo offline | SQLite, onboarding (PEN + 5 cuentas predefinidas), CRUD de movimientos (ingreso/gasto/**transferencia**), cuentas, categorías y **recurrentes simples** | Registrar y ver movimientos sin internet; saldos correctos con transferencias; recurrente vencido se genera una sola vez al abrir |
| 2. Dashboard BI | KPIs, gráficos, presupuestos, filtros, saldos | Cifras del dashboard coinciden con el historial (transferencias neutras) |
| 3. Capturas + IA | Bandeja, extracción Gemini (`gemini-3.8-flash`, respaldo `gemini-3.5-flash-lite`), confirmación editable | Una captura de Yape/banco genera una propuesta editable correcta |
| 4. Agente IA + exportación | Análisis guardado, Excel/CSV/PDF | El análisis se lee offline; los 3 formatos se abren bien fuera de la app |
| 5. Pulido y APK | Ícono desde el logo, firma, pruebas en modo avión | APK instalable en el celular; modo avión sin bloqueos |

---

## 14. Fuera de alcance en la v1

- Sincronización entre dispositivos o nube propia.
- Cuentas bancarias conectadas en vivo (open banking): Luquitas no lee credenciales bancarias.
- Conversión automática de monedas.
- Facturación, inventarios o reportes para terceros.
- Uso de la IA sin confirmación humana (registro automático silencioso).
- Bloqueo por PIN/huella y respaldo/restauración en la nube (backlog, §15).

---

## 15. Backlog / fases posteriores

- Bloqueo de la app con PIN o huella.
- Respaldo completo en un archivo (`luquitas-backup.json`) y restauración.
- Alertas locales de presupuesto (80 % y 100 %) con notificaciones offline.
- Metas de ahorro con progreso.
- Recordatorios/notificaciones para movimientos recurrentes (la generación automática simple sí es v1, §6.10).
- Lectura de capturas compartidas desde otras apps (intención "compartir imagen").

---

## 16. Decisiones cerradas (confirmadas por el usuario, 13 de diciembre de 2026)

1. **Moneda principal:** **sol (PEN)**. Es la moneda por defecto de cuentas y movimientos; cualquier movimiento en otra moneda se registra tal cual, sin conversión en la v1 (§9).
2. **Cuentas predefinidas:** **Efectivo, Yape, Plin, Banco, Tarjeta**, con nombres genéricos. No se especifica entidad bancaria ni existe campo para ello (§5.3, §6.6).
3. **Movimientos recurrentes:** **sí, versión simple en la v1** — diaria/semanal/quincenal/mensual, generación automática al abrir la app, sin duplicados, sin notificaciones (§6.10). Los recordatorios quedan en backlog (§15).
4. **Transferencias entre cuentas:** **sí, desde el día 1** — movimiento neutro entre cuentas propias que no cuenta como ingreso/gasto (§6.7, §9).
5. **Modelo Gemini gratuito por tarea:** capturas con **`gemini-3.8-flash`** (precisión) y análisis con **`gemini-3.5-flash-lite`** (velocidad/menos congestión), ambos del tier gratuito y cada uno con el otro de respaldo; nombres en constantes de código, con reverificación de disponibilidad/límites al implementar (§7.1). *(Ajustado tras la primera prueba: el análisis con el modelo principal tardaba demasiado.)*
6. **Versión mínima de Android:** **Android 8.0 (API 26)** en adelante, confirmado (§11).

Queda **cerrada la lista de pendientes**: la v1.1 está lista para implementarse cuando el usuario ordene empezar el código.

---

*Documento de especificaciones de Luquitas v1.1 — no incluye código. Las decisiones de §16 están cerradas; la implementación comienza solo cuando el usuario lo ordene expresamente.*
