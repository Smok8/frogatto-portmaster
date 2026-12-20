# Frogatto & Friends — APK Android v0.8

Port no oficial de Frogatto (módulo 5.1, español) para consolas Android
arm64 con mando físico (Retroid Pocket 5, Ayaneo Pocket Air Mini…).
La v0.1 se probó en Retroid (canvas 1920×1080, controles táctiles
ocultos al detectar mando) y murió cargando `alpha-colors.png`:
SDL en Android trata las rutas relativas como assets del APK.
La v0.2 devolvía rutas absolutas desde `module::map_file` y llegó
a la barra de carga, pero el filtro de imágenes anteponía
`images/` a la ruta absoluta de una paleta
(`images//storage/.../palette/chrome_to_brass.png`) y moría en
`bouncing_debris_chunk`. La v0.3 hace idempotentes filtro,
sonido y `map_file`: una ruta ya absoluta no se vuelve a prefijar.
La v0.3 ya daba la ruta absoluta correcta
(`/storage/.../game/palette/chrome_to_brass.png`) y SDL seguía
diciendo «Couldn't open asset»: en Android, `IMG_Load`/`SDL_LoadWAV`
por ruta van siempre a AssetManager, ni siquiera caen al filesystem
con rutas absolutas. La v0.4 carga imágenes y WAV desde el filesystem
real con `fopen` + `SDL_RWFromFP` (`IMG_Load_RW`, `SDL_LoadWAV_RW`,
`IMG_SavePNG_RW`), sin tocar AssetManager.
La v0.4 ya abría desde el filesystem real y dio ENOENT sobre `<game>/palette/chrome_to_brass.png`: `palette/` no vive en la raíz, sino en `modules/frogatto4/images/palette/`, y la absolutización del fallback de `map_file` rompía el segundo paso del filtro LOAD (anteponer `images/`). La v0.5 solo absolutiza rutas encontradas; las no encontradas vuelven relativas como en escritorio, y la app reextrae datos si falta algún fichero clave, sin borrar guardados. **La v0.5 ARRANCÓ en la Retroid de Smok** (2026-12-19): se juega, y en partida ensancha a 16:9 sin deformar; los menús se ven 4:3 (diseñados a 800×600). Problema de la v0.5: salía el teclado en pantalla y no se podía quitar. La v0.6 lo elimina: el motor ya no llama a `SDL_StartTextInput()` en Android (era cada frame en `level_runner.cpp`), el bootstrap pone `SDL_ENABLE_SCREEN_KEYBOARD=0`, el manifiesto lleva `windowSoftInputMode=stateAlwaysHidden|adjustNothing` y, si el IME apareciera, el botón atrás lo cierra sin llegar al juego. Sin cambio de aspecto: en 16:9 (1920×1080) la ventana virtual pasa de 800×600 a 1066×600 (tope del módulo), más escenario a los lados sin estirar; en 4:3 (Ayaneo) queda 800×600 exacto. Motor Anura compilado nativo (SDL2 + GLES), sin emulación. La v0.6 va a 60 fps en la Retroid OLED, pero en el agua no respondían los controles: `MOBILE_BUILD` ponía `TOUCH_SCREEN=true` y el script de nado esperaba el control táctil interno del juego ignorando mando/teclas. La v0.7 devuelve `TOUCH_SCREEN=false` (nuestro overlay inyecta teclas y el mando va por SDL), así se nada con cruceta/stick y con táctiles; de paso no se dibuja el control táctil interno duplicado.

- APK: `frogatto-android-v0.8.apk` (~503 MB)
- SHA-256: `93e7d7645be527ab3a12409c7e7b2efab8d65ac69e112138cd049441ec65c03f`
- Paquete `org.frogatto.android`, minSdk 24, target 34, solo arm64-v8a
- Firmado con clave debug (instalación manual, no Play Store)

## Instalación

1. Copia el APK a la consola (USB, tarjeta, red local…).
2. Ábrelo con el gestor de archivos y permite «instalar apps
   desconocidas» si Android lo pide. O por adb:
   `adb install -r frogatto-android-v0.8.apk`
   Actualizar desde v0.7: instalar encima, sin borrar datos;
   el sello de datos cambia y reextrae el juego conservando
   guardados (`.frogatto4/`).
3. Primer arranque: extrae los datos del juego (~600 MB, necesita
   ~1,2 GB libres entre APK y datos) con pantalla de progreso.
   Los siguientes arranques van directos.
4. Guardados en el almacenamiento de la app
   (`Android/data/org.frogatto.android/files/game/.frogatto4/`),
   se conservan al actualizar el APK.

## Controles

Mando físico (recomendado): cruceta/stick moverse (arriba hablar y
puertas, abajo agacharse), **A saltar, B lengua, Y ataque, X correr**,
Start menú/pausa, botón atrás Android = menú/salir.

**Táctiles de respaldo**: si no se detecta mando, aparecen cruceta
virtual a la izquierda, botones A/B/X/Y a la derecha y Start/Select
arriba en el centro (multitouch: cruceta + salto a la vez). Al conectar
un mando se ocultan solos; al desconectarlo reaparecen.

## Si falla

Pásame el logcat: `adb logcat -d > logcat.txt` tras el fallo, o el
`engine.log` en `Android/data/org.frogatto.android/files/game/`.
Di también consola, versión de Android y en qué punto muere
(extracción, pantalla negra, menú, partida).

## Licencia

Motor Anura zlib; contenido del juego en parte CC BY-NC-SA 4.0:
compartir gratis, con atribución y sin uso comercial. Dependencias
y licencias en `deps/licenses/` y dentro del APK (`assets/game.zip`
lleva `licenses/`).

## v0.8 — traducción española completada (2026-12-19)

La traducción oficial estaba al 43,3% (1.469/3.396, congelada en
2013) y salían frases en inglés. Completada: 1.927 cadenas vacías
traducidas, 275 fuzzy revisadas, 9 marcadores `${...}` corregidos
y 14 cadenas fuera de catálogo añadidas. Cobertura final
3.410/3.410 (100%, sin vacías ni fuzzy; idénticas solo nombres
propios/onomatopeyas). `es.po` suelto junto al APK. Misma
traducción en PortMaster v2.2 (completo + parche v2.1→v2.2).
