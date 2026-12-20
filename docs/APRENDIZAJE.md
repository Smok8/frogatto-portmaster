# Traspaso Frogatto — PortMaster v2.5 + Android v0.8

Pack para el agente de git de Smok (Smok8). Objetivo: crear repo(s) siguiendo su patrón `-portmaster`: README + COMO-SE-HIZO + BUILD + RELEASE + post Telegram, limitaciones honestas, español, botones Nintendo.

## Estructura sugerida
- Opción A (recomendada): un repo `frogatto-portmaster` con carpetas `portmaster/`, `android/`, `traduccion/`.
- Opción B: dos repos, `frogatto-portmaster` y `frogatto-android`. Preguntar a Smok antes de crear.

## Contenido
- `README.md` raíz, `ESTADO.md` estado/pruebas/hashes, `BUILD.md` builds ambos.
- `portmaster/`: COMO-SE-HIZO (965 líneas, historia v1→v2.5), README, launcher `Frogatto.sh`, `port.json` (version 4), gameinfo, cover, releases Telegram, informe build, parche, shim glibc, toolchain, validador shaders.
- `android/`: COMO-SE-HIZO, README, análisis Anura, PARCHES, CMake, bootstrap, manifiesto, build-apk, táctiles, release Telegram.
- `traduccion/`: `es.po` 100% (3.410/3.410) + informe.
- `comun/licenses/`: licencias y atribución.

## Qué subir / qué NO subir
- SÍ: documentación, launchers, parches, scripts, es.po, cover, licencias.
- NO: binarios grandes, zips jugables completos, APK, datos completos del juego en el repo. Esos van como assets de release SOLO si Smok aprueba.
- Licencia contenido: parte CC BY-NC-SA 4.0 — compartir sin uso comercial, con atribución. Motor Anura y Frogatto: ver `comun/licenses/`.
- No publicar nada sin confirmación de Smok de prueba en hardware.

## Historia y lecciones clave
### PortMaster
- v1–v1.6: recursión gl4es EGL por LD_LIBRARY_PATH, scripts PortMaster re-metiendo gl4es, doble instancia, ventana GL escritorio vs GLES Mali, shaders GLSL ES inválidos (vec*int, MRT gl_FragData[1], arrays dinámicos), detección GBM por /dev/dri/card0.
- v1.7 funcionó forzando Knulli LIBGL_FB=2 + SDL_VIDEODRIVER=mali + GLES2. v1.8 botones Nintendo a<->b x<->y. v1.9 optimización gl4es rompió arranque — opt-in de una en una.
- v2.0 estable 37-42 fps. v2.1/v2.2 runtime C++ forzado crasheó Firefly. v2.3 runtime condicional: sonda GLIBCXX_3.4.32, SYSTEM ruta v2.0, BUNDLED solo firmware viejo. v2.4 low-end+texturas16 (32→35 fps). v2.5 stable30 por defecto reversible conf/no-stable30, 28-30 jugable confirmado.
- Cero symlinks (exFAT), cover en raíz y carpeta juego, gameinfo ./frogatto/cover.png, port.json version 4.
### Android
- v0.1 spike arrancó ventana, murió alpha-colors.png: SDL resuelve rutas relativas contra AssetManager.
- v0.2 absolutizar, v0.3 idempotente, v0.4 RWops sobre FILE* evitando assets, v0.5 map_file fallback relativo para palette en modules.
- v0.6 teclado en pantalla por SDL_StartTextInput cada frame, desactivado. 60 fps Retroid OLED, 16:9 partida sin deformar, menús 4:3.
- v0.7 agua: TOUCH_SCREEN=true ignoraba mando al nadar, a false. Táctiles propios se ocultan con mando físico.
- v0.8 traducción española 100%.

## Pendientes
- PortMaster v2.5 zip sin probar tal cual en RG (stable30 sí vía opt-in), log amigo Knulli viejo BUNDLED, ROCKNIX sin confirmar.
- Android v0.8 reextracción/guardados/sin inglés en Retroid, Ayaneo 4:3.
