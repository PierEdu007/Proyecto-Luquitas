# Luquitas

<p align="center">
  <img src="assets/branding/logo-master.png" alt="Luquitas" width="140">
</p>

<p align="center"><strong>Cada sol, bajo control.</strong></p>

App Android de gestión de dinero **100 % offline** con IA opcional. Registra ingresos, gastos y transferencias por categoría, visualízalos en un dashboard tipo BI, expórtalos a Excel/CSV/PDF y deja que Gemini lea tus capturas de pantalla para registrarlas por ti (tú confirmas antes de guardar).

- **Sin cuenta, sin nube, sin rastreadores:** los datos viven solo en tu celular (SQLite local).
- **Funciona sin internet:** todo, excepto las funciones de IA.
- **Moneda principal:** sol (PEN · S/). **Android 8.0 en adelante.**
- **Interfaz** en español, con modo claro y oscuro, en el estilo visual de `docs/Diseño de interfaces.txt`.

---

## 📲 Instalar la app desde GitHub (sin compilar)

La forma más rápida es descargar el APK ya compilado desde los **Releases** del repositorio:

👉 **[Abrir descargas (Releases)](https://github.com/PierEdu007/Proyecto-Luquitas/releases)**

1. En la última versión publicada (ej. `v1.1.0`), descarga uno de estos archivos:
   - **`app-arm64-v8a-release.apk`** ⭐ recomendado para la gran mayoría de celulares Android modernos (20,5 MB aprox.).
   - **`app-release.apk`** universal (56 MB), si no sabes qué arquitectura tiene tu equipo. Sirve igual.
2. Copia el APK a tu celular (por cable, USB, nube, etc.) y ábrelo para instalarlo.
3. Android pedirá permiso para instalar desde “orígenes desconocidos” (origen: Archivos o tu navegador). Acéptalo **solo para esa instalación**; es el mecanismo normal de instalación lateral (sideload) de un APK personal.
4. Abre **Luquitas** y completa el onboarding: son tus 5 cuentas en soles (Banco, Yape, Plin, Efectivo, Tarjeta) con saldo inicial opcional. La clave de IA es opcional y se puede agregar después.
5. ¡Listo! Registra tu primer gasto con el botón **`+`**.

### Actualizar a una versión nueva

Descarga el APK de la nueva versión en Releases e instálalo **encima** del anterior. Conserva tus cuentas, movimientos, presupuestos y tu API key guardada.

### (Opcional) Activar la IA con Gemini

1. Ten internet y crea una **API key gratuita nueva y dedicada para Luquitas** en [Google AI Studio](https://aistudio.google.com/api-keys) → *Create API key* (recomendado: en un proyecto nuevo llamado `Luquitas`).
2. En la app ve a **Ajustes → Gemini IA → API Key**, pega la clave y toca **Guardar**. Queda cifrada en el almacenamiento seguro del teléfono.
3. Toca **Probar conexión** para verificarla.
4. Prueba en **Capturas**: sube o toma una captura → **Procesar** → revisa/edita lo leído → guardar.

> Modelo por tarea: capturas con `gemini-3.8-flash`; análisis/resumen con `gemini-3.5-flash-lite` (más rápido), tier gratuito. Sin internet, la IA no está disponible y el resto de la app funciona igual. Nunca subas la clave a un repositorio ni la compartas en capturas de pantalla.

---

## 🛠️ Compilar desde el código fuente

### Requisitos

- [Flutter](https://docs.flutter.dev/get-started/install) estable (desarrollado con Flutter **3.50.3** / Dart 3.14.3)
- JDK 21 (lo que trae Android Studio sirve) con `JAVA_HOME` apuntando a él
- Android SDK con `platforms;android-36` y `build-tools;36.0.0` instalados y licencias aceptadas (vía Android Studio o `sdkmanager`)
- Git

### Pasos

```bash
git clone https://github.com/PierEdu007/Proyecto-Luquitas.git
cd Proyecto-Luquitas

flutter pub get
flutter analyze
flutter test

# Ejecutar en un celular conectado con depuración USB:
flutter run

# Compilar APK
flutter build apk --release                       # universal
flutter build apk --release --split-per-abi       # uno por arquitectura (recomendado)
```

Los APK quedan en `build/app/outputs/flutter-apk/` (`app-arm64-v8a-release.apk`, `app-armeabi-v7a-release.apk`, `app-x86_64-release.apk`, `app-release.apk`).

> Los APK de los Releases están firmados con la clave de prueba de desarrollo (suficiente para instalación personal en tu propio celular). La clave/firma final de publicación **no** se versiona en este repositorio.

---

## ✨ Funcionalidades

- **Dashboard BI:** balance, ingresos vs. gastos, tasa de ahorro, saldos por cuenta, gráfico últimos 6 meses, gasto por categoría (dona), top comercios y presupuestos con semáforo (verde/ámbar/rojo). Filtros *Este mes* / *3M*.
- **Movimientos:** búsqueda, filtros por tipo (Gasto/Ingreso/Transferencia) y por cuenta, agrupados por día. Marcas visuales: *Captura IA* y *Recurrente*.
- **Registro manual:** monto, categoría, cuenta (y destino en transferencias), comercio, fecha, método de pago, nota y recurrencia (diaria/semanal/quincenal/mensual, se genera al abrir la app).
- **Transferencias entre cuentas:** neutras para el BI (mueven saldos, no son ingreso ni gasto).
- **Capturas con IA:** foto o galería → bandeja local (offline) → Gemini extrae monto, fecha, comercio y categoría → **confirmas editando** antes de guardar. Nunca se registra solo.
- **Análisis IA:** resumen del periodo con recomendaciones, guardado local y legible sin internet. Aviso: es orientación, no asesoría financiera profesional.
- **Exportar:** Excel (Resumen, Movimientos, Por categoría, Por mes, Presupuestos), CSV y PDF resumen, respetando los filtros actuales y sin internet.
- **Ajustes:** moneda PEN, categorías/cuentas/recurrentes administrables, tema claro/oscuro/automático, API key de Gemini (enmascarada, probar conexión, borrar) y borrado total de datos con doble confirmación.

## 🔒 Privacidad y modo offline

| | Sin internet | Con internet |
|---|---|---|
| Registro, dashboard, filtros, recurrentes, exportación | ✅ Todo funciona | ✅ |
| Leer capturas con IA / generar análisis | ⏸ Quedan pendientes en la bandeja | ✅ Solo cuando tú lo pides |

- Base de datos SQLite **solo en el dispositivo** (`luquitas.db`). Sin servidores propios, sin login, sin publicidad ni analíticas.
- La API key se guarda en el Keystore de Android, nunca en el código ni en el repositorio.
- En el **plan gratuito** de Gemini, Google indica que el contenido enviado puede usarse para mejorar sus productos: por eso solo se envía la captura que tú eliges y totales agregados — jamás credenciales bancarias.

## 🗂️ Estructura del proyecto

```
Proyecto-Luquitas/
├── android/                  # Proyecto Android (applicationId: com.edubran.luquitas, minSdk 26)
├── assets/
│   ├── logo.png              # Logo usado por la app
│   └── branding/
│       └── logo-master.png   # Logo maestro 1254×1254
├── docs/
│   ├── ESPECIFICACIONES.md   # Especificación funcional completa (v1.1)
│   └── Diseño de interfaces.txt  # Maquetas HTML/Tailwind de referencia visual
├── lib/
│   ├── main.dart             # Arranque, gate de onboarding y barra inferior iOS-like
│   ├── theme.dart            # Tokens claro/oscuro derivados del diseño
│   ├── models.dart           # Modelos, recurrentes y formato S/
│   ├── db.dart               # SQLite local + semillas PEN/cuentas/categorías
│   ├── store.dart            # Estado, cálculos BI, conexión real, IA y exportación
│   ├── services/
│   │   ├── gemini_service.dart   # Gemini: extracción JSON y resumen (modelo por tarea)
│   │   └── export_service.dart   # Excel / CSV / PDF + compartir
│   ├── widgets/common.dart       # Componentes estilo iOS (botones con escala, haptics, diálogos, fecha rueda)
│   └── screens/                  # Dashboard, movimientos, formulario, capturas, análisis, categorías/cuentas, ajustes, onboarding
├── test/models_test.dart     # Pruebas de recurrentes y formato de dinero
├── pubspec.yaml
└── README.md
```

Los APK compilados **no** se versionan en git (ver `.gitignore`); la forma de distribuirlos es la [página de Releases](../../releases).

## 🧱 Tecnología

Flutter 3.50 · Dart 3.14 · SQLite (sqflite) · Provider · connectivity_plus (estado real de internet vía DNS) · image_picker · flutter_secure_storage · http (Gemini REST) · fl_chart · excel · pdf · share_plus · Material 3 con transiciones Cupertino y scroll elástico estilo iOS.

## 📄 Documentación

- Especificaciones funcionales: [`docs/ESPECIFICACIONES.md`](docs/ESPECIFICACIONES.md)
- Referencia visual de diseño: [`docs/Diseño de interfaces.txt`](docs/Diseño%20de%20interfaces.txt)
