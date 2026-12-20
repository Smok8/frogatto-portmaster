# Cómo se hizo — Frogatto Android v0.6

Spike 2026-12-19. Reutiliza el port PortMaster
(`~/workspace/portmaster-frogatto/`): motor Anura parcheado y módulo
5.1 en español con shaders ya auditados a GLSL ES.

## Toolchain (`toolchain/`, ver `toolchain/VERSIONS.md`)

JDK Temurin 17, SDK 34 + build-tools 34.0.0, NDK r27d, instalados a
mano desde zips oficiales de Google porque `sdkmanager` no puede
descargar tras el proxy de la VM (Java+proxy falla, curl sí).
`source toolchain/env.sh` pone el entorno.

## Dependencias (`deps/`, ver `deps/VERSIONS.md`, `deps/build-deps.sh`)

Cross-compiladas arm64-v8a API 24, c++_static, PIC, página 16 KB:
SDL2 2.32.10 y SDL2_image 2.8.8 como .so (fuentes Java SDLActivity en
`deps/sdl2-java/`); estáticas: zlib, libpng, libjpeg-turbo, FreeType,
pixman, Cairo mínimo (imagen+PNG+FreeType, sin X11/fontconfig),
libogg/libvorbis, Boost 1.88 filesystem/regex/system/thread/date_time
sin ICU. Sin SDL_mixer ni SDL_ttf: Anura no los usa de verdad.

## Motor (`anura-src/` copia parcheada, `native/`, ver `native/PARCHES.md`)

- `libmain.so` (339 .cpp, C++17, -O3) para SDLActivity; `main` se
  renombra a `SDL_main` solo. Stripped: 22,5 MiB.
- Shim `GL/glew.h` → GLES3 (GLES2 con `-DANURA_GLES_VERSION=2`):
  flags de capacidades con valor correcto en ES, funciones vivas
  implementadas (multi-draw, teximage1d, QUADS expandidos…),
  fixed-function de editor como no-op con log.
- Shaders en `Shader::compile`: `#version 120→100`, precision highp
  inyectada, fuera sufijos `f` y extensiones ARB.
- Bootstrap Android: chdir al árbol del juego, `LANG=es_ES.UTF-8`,
  defaults `--no-compiled --textures32 --autopause --fullscreen`.
- Botón atrás = Escape; fondo/primer plano → autopause.
- IPC/servidor TBS cortado con `ANURA_NO_IPC=1` (Boost.Interprocess
  no enlaza en bionic; Frogatto no lo usa).
- Enlace: estáticas antes que SDL2_image (si no, png/z se resolvían
  contra sus símbolos internos), `-Bsymbolic-functions`,
  `--exclude-libs,ALL`. NEEDED solo SDL2, SDL2_image, GLESv3, EGL y
  sistema. Exporta `SDL_main`.

## APK (`app/`, ver `app/README.md`, `app/build-apk.sh`)

Sin Gradle (descargas Java+proxy rotas): javac + d8 + aapt2 +
zipalign + apksigner debug. `org.frogatto.android`, minSdk 24,
target 34, landscape inmersivo, sin permisos, icono desde el cover.

Datos: `assets/game.zip` (data+images+modules+licenses, sin
master-config para no duplicar `--module`) extraído en primer
arranque a `getExternalFilesDir()/game` con progreso, intercambio
atómico y sello por sha256, preservando `.frogatto4/` (guardados).
APK 503 MB; ~1,2 GB libres necesarios en la consola.

## Controles táctiles (`touch-controls/`)

Overlay Java sobre SDLActivity: cruceta virtual izquierda, A/B/X/Y
derecha, Start/Select arriba. Anura sondea estado de teclado, así
que inyecta teclas (`DPAD_*`, A=salto, S=lengua, D=ataque,
Shift=correr, Escape=menú) vía `dispatchKeyEvent`, sin código
nativo. Multitouch por pointerId, zonas seguras, y se oculta solo
al detectar mando físico (InputDeviceListener), reaparece al
desconectarlo.

## Verificado / sin probar

Verificado: deps y libmain ELF AArch64 página 16 KB, enlace sin
símbolos indefinidos ajenos, APK apksigner v2/v3 + zipalign OK,
aapt2 badging correcto, contenido auditado.
**Sin probar en Retroid Pocket 5 ni Ayaneo Pocket Air Mini** (no hay
dispositivo aquí): primer arranque, shaders contra drivers reales,
pérdida de contexto GL en segundo plano, mando, táctil, audio,
rendimiento y guardados están por confirmar en hardware.
Si falla: `adb logcat -d` y `engine.log` de la carpeta del juego.

## Fallo real v0.1 y arreglo v0.2

Probado por Smok en Retroid: ventana/contexto GLES 3.2 Adreno 650
OK, first clear/swap, canvas 1920x1080, controles tactiles visibles
y ocultos al detectar mando; muere en `SurfaceSDL` cargando
`alpha-colors.png`: "Couldn't open asset 'images/alpha-colors.png'".
Causa: `module::map_file` devolvia rutas relativas y SDL en Android
(IMG_Load/SDL_LoadWAV/SDL_RWFromFile) las resuelve contra el
AssetManager del APK, no contra el cwd con los datos extraidos.
Arreglo: en Android `map_file` absolutiza desde el cwd del juego,
lo que cubre imagenes (SurfaceSDL via filtro), sonido
(`sounds/` via map_file) y fuentes. VersionCode 2 / versionName 0.2
(el manifiesto manda sobre las opciones de aapt2).
APK v0.2 SHA-256 `734b051ba11c6b58db1cb5c152ea71cad5282dfe1e9b6b8dbfef7407aa9b65e9`,
firma debug v2/v3 verificada, sin probar en dispositivo.

## Fallo real v0.2 y arreglo v0.3

Probado por Smok en Retroid: llega a la barra de carga y
assertion en `custom_object_type` (`bouncing_debris_chunk`):
`palette/chrome_to_brass.png` ya mapeada a ruta absoluta pasaba
por el filtro LOAD de `main.cpp`, que anteponía `images/` sin
mirar, creando `images//storage/.../palette/chrome_to_brass.png`;
SDL lo trataba como asset y no existía. Doble absolutización.

Arreglo idempotente en tres capas: filtro LOAD/SAVE de
`main.cpp` devuelve la ruta tal cual si ya es absoluta;
`sound::map_filename` no antepone `sounds/` a absolutas;
`module::map_file` detecta prefijo conocido (`images/`,
`sounds/`, `palette/`, `data/fonts/`, `data/`) seguido de ruta
absoluta embebida y se queda con esta. Auditoría: paletas van
por `map_file("palette/...")` + filtro (el caso que fallaba),
imágenes por filtro, sonido por `map_filename`, fuentes por
`data/fonts/` constante + `map_file` (absolutiza una vez).
Táctiles ocultos con mando, español y guardados intactos;
instalación encima de v0.2 conserva datos extraídos.
VersionCode 3 / versionName 0.3. APK v0.3 SHA-256 `32cff3fe48ba9cc0c91668326f0fa93bc4832315c29a5174c38adb38af953f5d`,
firma debug v2/v3 verificada, sin probar en dispositivo.

## Fallo real v0.3 y arreglo v0.4

Probado por Smok en Retroid: mismo assertion
`bouncing_debris_chunk`, ahora con la ruta ya correcta
`/storage/emulated/0/Android/data/org.frogatto.android/files/game/palette/chrome_to_brass.png`,
pero SDL dice "Couldn't open asset '<ruta absoluta>'". Causa: en
Android `SDL_RWFromFile` —y por tanto `IMG_Load`, `SDL_LoadWAV` e
`IMG_SavePNG` por ruta— resuelve toda ruta contra el AssetManager
del APK, incluso las absolutas, sin caer al filesystem. Absolutizar
(v0.2/v0.3) no bastaba.

Arreglo: nuevo `anura-src/src/sdl_filesystem_rw.hpp`. En Android
abre con `fopen` y entrega a SDL un RWops sobre el `FILE*`
(`SDL_RWFromFP(fp, SDL_TRUE)`): `IMG_Load_RW`, `IMG_SavePNG_RW` y
`SDL_LoadWAV_RW`, todos con `freesrc=1`. Fuera de Android conserva
la llamada original por ruta. Auditoría de puntos SDL que abren
ficheros del juego: imágenes en `kre/SurfaceSDL.cpp` (constructor y
`createFromFile`; el `FROM_DATA` ya era `IMG_Load_RW` sobre memoria)
y guardado PNG en `savePng`; WAV en `sound.cpp` (carga normal y
utilidad `validate_waves`); utilidades de compilación de objetos en
`utility_object_compiler.cpp` (2 cargas + 2 guardados). Sin
SDL_mixer en el motor (mezclador propio) y sin SDL_ttf en el build
(`FontSDL.cpp` excluido en CMake; las fuentes van por FreeType
`FT_New_Face`, filesystem real — aun así `FontSDL` queda parcheado
con `TTF_OpenFontRW` sobre `FILE*` por si se incluye algún día).
OGG va por `ov_fopen` y PNG de Cairo por
`cairo_image_surface_create_from_png`: stdio directo, sin SDL.
Verificación: el `libmain.so` stripped ya no referencia `IMG_Load`
ni `SDL_LoadWAV` (solo las variantes `_RW` y `SDL_RWFromFP`).
Táctiles ocultos con mando, español y guardados intactos;
instalación encima de v0.3 conserva datos extraídos.
VersionCode 4 / versionName 0.4. APK v0.4 SHA-256 `4e727dd580444ea3bb063c611690f54dca31c60991c83789789724f669abb2ad`,
firma debug v2/v3 y zipalign verificados, sin probar en dispositivo.

## Fallo real v0.4 y arreglo v0.5

Probado por Smok en Retroid: mismo assertion
`bouncing_debris_chunk`, ya sin "asset": `Couldn't open
/storage/emulated/0/Android/data/org.frogatto.android/files/game/palette/chrome_to_brass.png:
No such file or directory`. Diagnóstico: `palette/` no existe en la
raíz del juego ni en el origen PortMaster; las 36 paletas viven en
`modules/frogatto4/images/palette/` y sí van dentro de
`assets/game.zip`. El flujo de escritorio es en dos pasos:
`surface_palette.cpp` pide `map_file("palette/x.png")`, que no lo
encuentra en ninguna base (`modules/frogatto4/palette/`, raíz) y
devuelve la ruta relativa tal cual; después el filtro LOAD de
`Surface` (main.cpp) antepone `images/` y `map_file` sí encuentra
`modules/frogatto4/images/palette/x.png`. La absolutización Android
del fallback de `map_file` (v0.2) rompía el segundo paso: devolvía
`<game>/palette/x.png` absoluta, el filtro la dejaba pasar por
idempotente (v0.3) y el `fopen` de la v0.4 dio ENOENT. No era
extracción incompleta.

Arreglo: en `module::map_file`, si el fichero se encuentra bajo
alguna base se devuelve absoluto como hasta ahora; si no se
encuentra, se devuelve la ruta relativa sin absolutizar, como en
escritorio, para que el cargador que antepone carpeta (`images/`,
`sounds/`) reintente y acierte. Además, `GameData.isUpToDate()`
comprueba ahora ficheros clave (`data/shaders.cfg`,
`images/alpha-colors.png`, `module.cfg`, `data/palettes.cfg`,
`modules/frogatto4/images/palette/chrome_to_brass.png`): si falta
alguno, re-extrae aunque el sello `.data-version` coincida,
preservando `.frogatto4/` (guardados). No hay que borrar datos.
Táctiles ocultos con mando, español y guardados intactos;
instalación encima de v0.4 conserva datos extraídos.
VersionCode 5 / versionName 0.5. APK v0.5 SHA-256
`d439e446e58ba697b230b3de8432cd0ce0241f6d885fd8d838bbaf0b9123cf53`,
firma debug v2/v3 y zipalign verificados, sin probar en dispositivo.

## Arranque real v0.5 y arreglo v0.6 (teclado en pantalla)

**La v0.5 arrancó en la Retroid de Smok** (2026-12-19): el juego
carga y se juega. Dos observaciones suyas: salía el teclado en
pantalla y no se podía quitar, y la imagen se veía 4:3; al entrar
en partida confirmó que **sí escala a 16:9**.

Teclado: causa raíz en el motor, `level_runner.cpp` llamaba a
`SDL_StartTextInput()` en cada frame de partida; en Android eso
abre el IME y, al repetirse la llamada, cerrarlo a mano no servía.
Frogatto no necesita entrada de texto en partida. Arreglo en tres
capas, sin tocar el overlay táctil (ya era `setFocusable(false)`):

1. Motor: en Android esa llamada pasa a `SDL_StopTextInput()`
   (`#if defined(__ANDROID__)`; escritorio intacto). Verificado en
   el binario: `libmain.so` ya no referencia `SDL_StartTextInput`,
   solo `SDL_StopTextInput`.
2. Bootstrap (`native/android_bootstrap.cpp`):
   `SDL_HINT_ENABLE_SCREEN_KEYBOARD=0` con `SDL_HINT_OVERRIDE` y
   `SDL_StopTextInput()` al arrancar.
3. Android: `windowSoftInputMode="stateAlwaysHidden|adjustNothing"`
   en ambas actividades del manifiesto, y `FrogattoActivity`
   oculta el IME en `onCreate`/`onResume`/foco sin quitar el foco
   a SDL; si el teclado estuviera visible, el botón atrás lo
   cierra y se consume (no llega al juego como Escape). Sin
   teclado, atrás sigue yendo a SDL (menú/pausa) como hasta ahora.

Aspecto, sin cambios (no forzar nada que rompa menús/HUD): el
ensanchado ya lo hace el propio motor. El módulo pide ventana
virtual 800×600 con `--virtual-window-width-max=1066` y
`--auto-size-window` (`module.cfg`); al crear la ventana,
`preferences::adjust_virtual_width_to_match_physical` calcula
`ideal = 600 * ancho_fisico / alto_fisico` y lo capa a 1066.
En Retroid 1920×1080: ideal 1066 → virtual **1066×600**, más
escenario a izquierda/derecha sin deformar (confirmado por
Smok en partida). En una 4:3 tipo Ayaneo (p. ej. 1280×960):
ideal 800 → **800×600 exacto**. Los menús/HUD están diseñados a
800×600 y se ven 4:3 con bandas; es el comportamiento de diseño,
no un fallo, y no se ha tocado.

Táctiles ocultos con mando, español y guardados intactos;
instalación encima de v0.5 sin borrar datos (game.zip reutilizado,
sin cambios de datos). VersionCode 6 / versionName 0.6.
APK v0.6 SHA-256
`98d950632498617b44c8c9678de9fb86065b927e1912c8956afcae5a28b9fc51`,
firma debug v2/v3 y zipalign verificados, badging correcto.
Sin probar en dispositivo: confirmar que ya no sale el teclado,
que atrás abre menú en partida y que el 16:9 se mantiene.

## v0.7 — en el agua no funcionaban los controles (2026-12-19)

Smok confirmó v0.6 en Retroid Pocket 5 OLED a 60 fps, pero al
entrar en el agua los controles no respondían. Causa: el build
define `MOBILE_BUILD=1`, y `formula_constants.cpp` devolvía
`TOUCH_SCREEN=true`. El script del juego
(`frogatto_playable.cfg`, `process_movement_internal`) tiene dos
ramas al nadar: con `TOUCH_SCREEN` usa `ctrl_x/ctrl_y` del control
táctil interno del juego (`underwater_controls`) e ignora
cruceta/stick/teclas; sin él usa `ctrl_left/right/up/down`. En
tierra las direcciones sí funcionaban, por eso solo fallaba
nadando. En PortMaster no hay `MOBILE_BUILD` y nadaba bien.

Arreglo: `TOUCH_SCREEN` devuelve `false` siempre en este build
(se mantiene `MOBILE_BUILD` para LOW_END_SYSTEM, profiler y
diálogos). Nuestro overlay táctil inyecta teclas
(`KeyInjector` → `dispatchKeyEvent` → estado de teclado SDL) y el
mando va por SDL GameController (`joystick.cpp`), así que la rama
de escritorio sirve para ambos. Efectos laterales asumidos: no se
dibuja el `touch_controls.cfg` interno (duplicaba nuestro
overlay) y los textos del tutorial dicen la tecla en vez de
«Tap». Motor recompilado arm64, `libmain.so` stripped (23 MB),
game.zip reutilizado. VersionCode 7 / versionName 0.7 (ojo: el
manifiesto manda sobre VERSION_CODE/VERSION_NAME del script, hay
que editarlo; y `build-apk.sh` no hace strip, se pasa
`LIBMAIN=` con copia stripped o el APK sale de 818 MB).
APK v0.7 SHA-256
`e175a46c809758c8dccf3a9bf45239fb4068a646c2ba35c86af444ac42956092`,
503 MB, firma debug v2/v3 verificada, badging correcto.
Instalación encima de v0.6 sin borrar datos. Sin probar en
dispositivo: confirmar nado con mando y con táctiles.

## v0.8 — traducción española completada (2026-12-19)

Auditoría en `traduccion-es.md`: es.po oficial 43,3%, 1.927
vacías (~17.600 palabras), 275 fuzzy, 9 marcadores desajustados.
Trabajo en `traduccion-work/`: lotes JSON de 184 entradas
(vacías+fuzzy+marcadores), glosario de la traducción existente,
fusión con `merge.py` (quita flags fuzzy revisadas, actualiza
PO-Revision-Date) y validación con `validate.py`: 3.410/3.410
traducidas (100%), 0 vacías, 0 fuzzy, marcadores `${...}` y
etiquetas `<em>` coinciden, escapes solo `\n \t \"` (los que
acepta el parser PO de Anura en `i18n.cpp`), 14 cadenas fuera
de catálogo añadidas. Quedan 94 diferencias de nº de `\n` en
traducciones preexistentes (ajuste de caja de diálogo, no se
tocaron). Idénticas al inglés: 55, nombres propios/onomatopeyas.

Integración: es.po copiado al paquete PortMaster
(`package/frogatto/modules/frogatto4/locale/es/LC_MESSAGES/`),
manifiesto a versionCode 8 / 0.8, libmain actual stripped con
llvm-strip del NDK, `build-apk.sh` sin `--reuse-game-zip`:
game.zip nuevo (sha256 157621a9…) → sello de datos cambia →
reextracción en el primer arranque conservando guardados.
APK v0.8 SHA-256 `93e7d7645be527ab3a12409c7e7b2efab8d65ac69e112138cd049441ec65c03f`, 503 MB, firma debug v2/v3 y
zipalign verificados, badging 0.8, es.po dentro de
assets/game.zip verificado por hash (32fd20cc…).

PortMaster: `frogatto-v2.2.zip` completo (SHA-256
fd9eed68ab9659e6cf886e811039a57753c158c21c5b2c46b2fd7911fbc66bb5)
y parche `frogatto-v2.1-a-v2.2-parche.zip` 636 KB (SHA-256
634ba0f80dc6efe1e39bef8ac7d04c2ddc62323d934d7406e2ba0b7141ac67bd)
con solo es.po + README + port.json, para descomprimir encima
de `ports/`. Sin probar en dispositivo la v0.8/v2.2: confirmar
que reextrae, guarda partida y ya no salen frases en inglés.
