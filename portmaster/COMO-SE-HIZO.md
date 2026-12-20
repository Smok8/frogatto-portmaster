# Frogatto & Friends para PortMaster: cómo se hizo

Documento técnico reproducible del port v1, escrito el 2026-12-18.
Donde un dato no consta, se dice explícitamente.

## 1. Objetivo y hardware destino

- Juego: **Frogatto & Friends**, módulo 5.1 sobre el motor **Anura**
  (C++17, scripting FFL, SDL2, OpenGL 2.1/GLEW, Cairo, FreeType,
  Boost, Dear ImGui, GLM). Ventana virtual 800×600.
- Consola de referencia: Anbernic RG40XX H, H700 aarch64, 1 GB RAM,
  640×480, Knulli Firefly (ROCKNIX debería valer, sin probar).
- Entregable: `frogatto-v1.zip` (509.221.594 bytes, ~486 MB,
  7.322 entradas, SHA-256
  `4344794573b1a0b931d477ab1a9fcb8241970c37fca7b55411288f6a581693a7`)
  instalable por `autoinstall`, juego
  completo dentro, español, fullscreen 640×480 (virtual 800×600
  escalado 0,8, texto legible en captura real), mando nativo,
  guardados en `frogatto/conf/.frogatto4/`, cover/screenshot PNG
  640×480 en raíz y dentro de `frogatto/`, cero symlinks.
- Nada se ha subido a PortMaster ni a GitHub.

## 2. Fuente oficial y licencias

- Módulo: `github.com/frogatto/frogatto`, HEAD
  `5ae22a16048795b4c1f049022c158b51c5d83a2c` (2026-10-29).
  Es solo el módulo: va en `modules/frogatto4/` del motor.
- Motor: `github.com/anura-engine/anura`, HEAD
  `682c2dc7f1c5cdae1ab8acc4ac8296f12c41a766` (2026-12-18).
  Aporta `data/`, `images/` y módulos `gui` (depende de `icons` y
  `lib_2d`), que el módulo frogatto4 declara como dependencia.
- Ambos repos quedaron marcados por el sistema en comprobación de
  riesgo de ejecución; Smok autorizó expresamente compilar y
  probar ambos en esta máquina (2026-12-18).
- Licencias (verificadas en los `LICENSE` de cada repo):
  - Motor Anura: **zlib**.
  - Juego en general: **CC BY 3.0**.
  - **CC BY-NC-SA 4.0**: `data/levels`, `images/characters`,
    `images/tiles`, `sounds`, `music`, conversiones de audio,
    historia, diseños y nombres de personajes.
  - Conclusión: empaquetable **no comercial con atribución** y
    share-alike; no es totalmente libre. El zip lleva
    `frogatto/licenses/ATTRIBUTION.txt` con la nota NC clara,
    textos de licencia y copyright de cada librería empaquetada.

## 3. Entorno y dependencias

Sin tocar apt/dpkg del sistema: `work/fetch-debs.py` (heredado de
Warmux) descarga .deb de Ubuntu noble y los extrae en prefijos
locales `work/host-prefix` (amd64, 99+ paquetes) y
`work/arm64-prefix` (arm64, 339+ paquetes, sysroot de la cruzada).

Paquetes dev pedidos: Boost filesystem/locale/regex/system, SDL2 +
image/mixer/ttf, GLEW, Cairo, FreeType, Vorbis/Ogg, zlib, libGL,
libGLU; en arm64 además libc6-dev, libstdc++-13-dev, EGL/GLES dev.
Trampas encontradas:

- Faltan runtimes que el dev no arrastra en el prefijo:
  `libboost-locale1.83.0`, `libsdl2-2.0-0`, `libsdl2-mixer-2.0-0`,
  `zlib1g`, `libfreetype6`, `libvorbisfile3`… los `.so` de dev
  quedan colgando y CMake/make fallan con "No rule to make target".
  Se piden los runtime explícitamente.
- SDL2 y SDL2_mixer: CMake elige los `.a` estáticos y el enlace
  muere (`XConvertSelection`, DSO missing). Se fuerzan los `.so`
  con `-DSDL2_LIBRARY=...libSDL2main.a;...libSDL2.so` y
  `-DSDL2_MIXER_LIBRARY=...libSDL2_mixer.so`. En consola además
  interesa el SDL2 del CFW (KMSDRM + mapping de mando).
- FreeType/Vorbis/zlib estáticos rompen el enlace (png, etc.):
  se fuerzan compartidos igual.
- Include multiarch: hay que añadir
  `-I<prefijo>/usr/include/<triplete>` o `SDL2/_real_SDL_config.h`
  no aparece.
- Sysroot arm64 noble (usr-merged): los linker scripts de glibc
  buscan `/lib/aarch64-linux-gnu/libc.so.6` y
  `/lib/ld-linux-aarch64.so.1` dentro del sysroot; se crean
  symlinks en `arm64-prefix/lib/` hacia `usr/lib/aarch64-linux-gnu/`
  (solo en el sysroot de build, nunca en el zip).

## 4. Parches (en `frogatto/licenses/portmaster.patch`)

1. **Fuera Boost.Locale** (`src/xhtml/xhtml_text_node.cpp`): su
   único uso en todo el motor era `to_upper`/`to_lower` para el
   `text-transform` de CSS, pero arrastraba ICU (~35 MB). Se
   sustituye por conversión ASCII + Latin-1 (cubre ñ y acentos).
2. **CMake sin locale**: `find_package(Boost ... filesystem regex
   system)` sin el componente `locale`.
3. Boost **compartido**, no estático: el `.a` de regex enlaza ICU
   (`-licu*`), los `.so` de Ubuntu no. Se empaquetan los 4 `.so`
   de Boost (filesystem/regex/system/atomic, ~0,6 MB).

Sin más parches: el mando ya viene mapeado de serie
(`data/controls.cfg`: cruceta, A confirmar, B cancelar, Start menú;
en partida A saltar, B lengua, Y ataque, X correr, según
`src/joystick.cpp` + enum de `src/controls.hpp`).

## 5. Build x86_64 y smoke

```bash
cmake -S source/anura/buildsystem/linux-dynamic -B work/build-host \
  -DCMAKE_BUILD_TYPE=Release -DCMAKE_PREFIX_PATH=$HP/usr \
  -DCMAKE_CXX_FLAGS="-I$HP/usr/include/x86_64-linux-gnu" \
  -DSDL2_LIBRARY="$HP/usr/lib/x86_64-linux-gnu/libSDL2main.a;$HP/usr/lib/x86_64-linux-gnu/libSDL2.so" \
  -DSDL2_MIXER_LIBRARY=$HP/usr/lib/x86_64-linux-gnu/libSDL2_mixer.so \
  -DFREETYPE_LIBRARY_RELEASE=$HP/usr/lib/x86_64-linux-gnu/libfreetype.so \
  -DVorbis_File_LIBRARY=$HP/usr/lib/x86_64-linux-gnu/libvorbisfile.so \
  -DZLIB_LIBRARY_RELEASE=$HP/usr/lib/x86_64-linux-gnu/libz.so
cmake --build work/build-host --parallel 4
```

- CMake FetchContent descarga ImGui v1.89.7 y GLM 1.0.0 dentro de
  `source/anura/buildsystem/linux-dynamic/build/src/` (ojo: si
  configuras host y arm a la vez, se pisan y faltan headers).
- Release = `-O3 -flto=4` (GCC): el enlace LTO tarda minutos.
- Staging de datos con `work/stage-data.sh` (ver §7) en
  `work/stage-host`, binario al lado, Xvfb 640×480, mando virtual
  tipo RG (shim LD_PRELOAD de Edgar, `work/virtual-pad.so`),
  capturas con ffmpeg x11grab.
- Resultado verificado: título en español ("Nuevo juego / Cargar
  juego", v5.1), caminar con cruceta, y partida real en
  "Bosque Siniestro" (`--level=foreboding-forest.cfg`, el nombre
  va sin ruta) con HUD y enemigos. Capturas en `work/screenshots/`
  (`01-menu-host.png` = cover, `12-level-host.png` = screenshot).
- El locale es_ES.UTF-8 no existe en esta máquina y aun así el
  juego salió en español (lee `LANG`).

## 6. Build aarch64 (cruzada)

Toolchain clang/lld como en Warmux (`work/cross-bin/aarch64-cxx`:
`clang --driver-mode=g++ --target=aarch64-linux-gnu
--sysroot=work/arm64-prefix -fuse-ld=lld`), con
`work/toolchain-aarch64.cmake` (find-root solo en el sysroot,
pkg-config apuntando al prefijo).

```bash
cmake -S source/anura/buildsystem/linux-dynamic -B work/build-arm \
  -DCMAKE_TOOLCHAIN_FILE=$PWD/work/toolchain-aarch64.cmake \
  -DCMAKE_BUILD_TYPE=RelWithDebInfo \
  -DCMAKE_PREFIX_PATH=$AP/usr \
  -DCMAKE_CXX_FLAGS="-I$AP/usr/include/aarch64-linux-gnu -O3 -DNDEBUG -Wno-unused-command-line-argument -Wno-error=unused-but-set-global" \
  -DBoost_USE_STATIC_LIBS=OFF \
  -DSDL2_LIBRARY="$AP/usr/lib/aarch64-linux-gnu/libSDL2main.a;$AP/usr/lib/aarch64-linux-gnu/libSDL2.so" \
  -DSDL2_MIXER_LIBRARY=$AP/usr/lib/aarch64-linux-gnu/libSDL2_mixer.so
cmake --build work/build-arm --parallel 4
```

- RelWithDebInfo + `-O3 -DNDEBUG` a mano: el Release de Anura mete
  ThinLTO con `-flto-jobs=` vacío en clang y no compensa.
  Binario con debug 189 MB → `aarch64-linux-gnu-strip` → 17 MB.
- clang 23 + `-Werror` del proyecto: `http_server.cpp` cae por
  `-Wunused-but-set-global`; se degrada solo ese warning.
- GLIBC máximo del binario: **2.38** (símbolos `__isoc23_*` de los
  headers noble), GLIBCXX máximo 3.4.32. Para CFW con glibc vieja
  va el preload `libfrogatto-compat.so` (mismo shim que TORCS:
  `__isoc23_*` y `fmod/fmodf@GLIBC_2.38` sobre entradas 2.17,
  `work/glibc-compat.c` + version script).
- **OpenGL**: el binario pide `libOpenGL.so.0` y `libGLX.so.0`.
  En consola no hay GL de escritorio: se reutiliza el **gl4es de
  TORCS v1.2** (build GBM + EGL wrapper, el que Knulli espera con
  `LIBGL_FB=4`). Con `patchelf --replace-needed` se reescriben
  ambos NEEDED a `libGL.so.1` para que haya una sola instancia de
  gl4es; en `gl4es.aarch64/` van `libGL.so.1`, `libEGL.so.1` (con
  símbolos egl reales) y `libOpenGL.so.0` como **copia real**
  (nunca symlink: exFAT lo convierte en texto de 10 bytes, lección
  de TORCS v1.1). GLEW encuentra `glXGetProcAddress` en gl4es.
- Librerías empaquetadas en `frogatto/libs.aarch64/` (copias
  reales, con su copyright en `licenses/`): Boost x4, Cairo +
  pixman + fontconfig + expat + cadena X11/xcb (Cairo de Ubuntu
  enlaza Xlib aunque Anura solo usa superficies de imagen y
  FreeType; sin X11 en el CFW el loader moriría), GLEW, GLU,
  vorbisfile/vorbis/ogg, FreeType, png16, zlib, brotli, bsd/md,
  bz2 y el compat de glibc. Del CFW se esperan SDL2/image/mixer/ttf
  (Warmux ya demostró que Knulli los trae), libstdc++, libm, libc.
  Script: `work/bundle-libs.sh`.

## 7. Datos: qué va y qué no va en el zip

`work/stage-data.sh <destino>` monta la raíz del motor:

```
frogatto/
  frogatto.aarch64  master-config.cfg  cover.png  screenshot.png
  data/ images/                 (del repo Anura)
  modules/frogatto4/            (repo Frogatto, sin .git)
  modules/gui/ modules/icons/ modules/lib_2d/
  libs.aarch64/ gl4es.aarch64/ licenses/ conf/
```

Exclusiones (el repo completo son 1,9 GB):
- `music_aac/` y `sounds_wav/` (formatos alternativos, 218 MB).
- `music/Unused`, `music/Deprecated`, `sounds/unused` (124 MB).
- `sounds/resist-impact-metal*.wav`: 6×30 MB sin ninguna
  referencia en `data/` (verificado por grep).
- `images/deprecated`, `utils/`, `po/`, instaladores y metadatos.
- Quedan 582 MB de datos; la música OGG original (320 MB tras
  exclusiones) es lo que manda en el tamaño del zip. Los WAV de
  efectos comprimen muy bien en zip. No se ha recomprimido audio:
  sería obra derivada NC-SA y perdería calidad.

## 8. Launcher (`Frogatto.sh`)

Patrón de los ports anteriores + diagnóstico de TORCS:

- `control.txt`/`mod_<CFW>.txt`, `get_controls`, `GAMEDIR` directo
  a `ports/frogatto` (sin duplicar carpeta).
- `HOME=conf/` → guardados en `conf/.frogatto4/`, español forzado.
- gl4es según `libgl_<CFW>.txt`: `SDL_VIDEO_GL_DRIVER` y
  `SDL_VIDEO_EGL_DRIVER` a los del port, `LIBGL_STACKTRACE=1`.
- Pre-flight: existe → `chmod +x` → ejecutable; archivos clave;
  `ld-linux --list` al log.
- gptokeyb kill-only (Select+Start sale; el mando es nativo).
- Arranque: `frogatto.aarch64 --module=frogatto4 --fullscreen
  --width=640 --height=480 --no-tests`. La ventana virtual
  800×600 la pone el `module.cfg`.
- Fallback único si muere antes de crear ventana GL (sin
  "canvas size" en el log): EGL del sistema, `LIBGL_FB=3`,
  `LIBGL_NOEGLERROR=1`, como en TORCS.

## 9. Verificación

- x86_64: compila, título y partida en español a 640×480 con
  mando virtual, capturas reales (cover/screenshot del zip).
- aarch64: compila y enlaza; bajo QEMU + Xvfb carga datos, crea
  ventana GL 640×480 con Mesa del sysroot, renderiza la pantalla
  "Cargando nivel" en español y construye el nivel del título
  (FFL bajo QEMU es muy lento: minutos; en la RG debería ser
  mucho menos, pero la carga inicial puede tardar).
  Con gl4es en QEMU/X11 segfaultea, como era de esperar fuera de
  KMSDRM/GBM: esa ruta solo se prueba en la RG real.
- Zip: `unzip -t`, `bash -n`, layout simulado, bits ejecutables
  dentro del zip, cero symlinks, sin logs, SHA-256 final.
- **Sin probar en RG real**: arranque gl4es en Knulli Firefly,
  rendimiento con 1 GB, audio, salida limpia. Si falla, pedir
  `log.txt` completo de `ports/frogatto/`.

## 10. Trampas para el futuro

- FetchContent de ImGui/GLM escribe dentro del árbol fuente:
  no configurar dos builds a la vez.
- Cambiar `CMAKE_CXX_FLAGS` recompila los 345 objetos; si el
  cambio es solo de warnings, `touch` a los `.o` ahorra 15 min.
- El título es jugable: se camina hasta la puerta y se pulsa
  arriba. Para smoke de partida, `--level=<nombre>.cfg` sin ruta.
- `master-config.cfg` tiene que estar junto a `modules/` o no
  hace nada; el módulo se llama `frogatto4` aunque el repo sea
  `frogatto` (id en module.cfg: `frogtto4`, errata upstream).

## 11. v1.1 (19-12-2026): fallo real en RG y lección fbdev/EGL

La v1 se probó en la RG40XX H real de Smok (Knulli Firefly) y
murió con segfault (139) en los dos intentos, sin una sola línea
del motor ni de gl4es. El log sí traía el dato clave:
`LIBGL_ES=2 LIBGL_FB=2`, no `LIBGL_FB=4` como en el log de TORCS.

Valores de `LIBGL_FB` en gl4es (init.c): 1 = framebuffer directo,
2 = framebuffer + FBO intermedio, 3 = pbuffer (solo si se compiló
con X11; nuestro gl4es es NOX11, así que el fallback `LIBGL_FB=3`
de la v1 no hacía nada), 4 = GBM/DRM. Es decir, PortMaster ya
pedía el modo correcto para H700: sin `/dev/dri`, pantalla
`/dev/fb0` con el blob Mali fbdev, GBM imposible. Que TORCS
recibiera 4 y Frogatto 2 en la misma consola indica que
`libgl_knulli.txt` decide por dispositivo/detección (su línea 10
llama a `glxinfo`, ausente); no hay que fiarse de un valor fijo ni
forzar GBM: hay que respetar el del CFW y solo intentar GBM si
existe `/dev/dri/card0`.

Causa raíz del segfault silencioso: el launcher exportaba
`LD_LIBRARY_PATH=.../libs.aarch64:.../gl4es.aarch64:...`. El loader
de gl4es busca la EGL real con dlopen por nombre
(`libEGL.so.19`, `.so`, `.so.1`...) y el primer `libEGL.so.1` en la
ruta era nuestro propio wrapper EGL: gl4es se cargaba a sí mismo
como EGL real y recursaba hasta reventar la pila, antes de imprimir
nada. En QEMU no se vio porque el sysroot sí tiene `libEGL.so`
(Mesa), que se encuentra antes que el `.so.1` del wrapper.

Arreglo v1.1, sin recompilar gl4es (el binario ya soporta fbdev;
GBM=ON no estorba, simplemente no se usa sin DRM):

- `gl4es.aarch64` fuera de `LD_LIBRARY_PATH`. El binario encuentra
  `libGL.so.1` por RUNPATH `$ORIGIN/gl4es.aarch64:$ORIGIN/libs.aarch64`
  (patchelf), y GLEW/GLU por `$ORIGIN/../gl4es.aarch64`; a GLEW se
  le reescribió el NEEDED `libOpenGL.so.0` -> `libGL.so.1` para que
  comparta la única instancia de gl4es.
- El launcher detecta la EGL/GLES reales del firmware
  (`/usr/lib64`, `/usr/lib`, `/lib64`, `/lib`,
  `/usr/lib/aarch64-linux-gnu`; `libEGL.so.1`/`libmali.so`,
  `libGLESv2.so.2`) y exporta `LIBGL_EGL`/`LIBGL_GLES` absolutos.
- Reintentos por evidencia, solo si muere antes de "canvas size":
  1) modo del CFW tal cual, 2) `LIBGL_FB=1` fbdev directo,
  3) `LIBGL_FB=4` GBM solo si existe `/dev/dri/card0`,
  4) EGL del sistema sin wrapper. Así sigue compatible con
  Knulli/muOS fbdev y con ROCKNIX/KMS, no solo con esta consola.
- Diagnóstico en el log: `/dev/fb0`, `/dev/dri`, librerías
  EGL/GLES/Mali del sistema, `LIBGL_EGL/GLES` elegidas y loader.

Verificación v1.1: QEMU aarch64 con `LD_LIBRARY_PATH` solo
`libs.aarch64` resuelve `libGL.so.1` desde `gl4es.aarch64` por
RUNPATH, gl4es inicializa y el motor arranca (aborta después al
crear contexto GL con vídeo dummy, esperable en QEMU). QEMU no
prueba el Mali fbdev real: falta la prueba en la RG.

### v1.2 (19-12-2026): v1.1 también segfault en la RG, tres defectos

Log real v1.1 (Knulli Firefly H700): segfault 139 en los intentos
LIBGL_FB=2, =1 y EGL del sistema, sin una línea del motor. Leyendo el
log contra el paquete salieron tres cosas:

1. `LD_LIBRARY_PATH` seguía conteniendo `gl4es.aarch64`
   (`libs:gl4es:libs:`) aunque el launcher v1.1 no lo pone: lo meten
   los scripts de PortMaster que se cargan con `source`
   (control/mod/libgl). La v1.2 lo registra en cada etapa
   (inicio/tras libgl/limpio) y elimina cualquier entrada `gl4es`
   tras cargar `libgl_*.txt`, dejando solo `libs.aarch64`.
2. Había **dos instancias de gl4es** cargadas: `libGL.so.1` para el
   binario/GLEW y `libOpenGL.so.0` (copia del mismo gl4es, SONAME
   `libGL.so.1`) para el `libGLU` de Ubuntu; el loader del log
   muestra ambas mapeadas. A GLU se le reescribió el NEEDED
   `libOpenGL.so.0` -> `libGL.so.1` (edición binaria de la cadena en
   `.dynstr`, mismo tamaño con relleno NUL; verificado con readelf)
   y `libOpenGL.so.0` sale del paquete: una sola instancia.
3. El silencio era en parte un artefacto: `master-config.cfg` decía
   `--log-file=log.txt`, el mismo fichero al que el launcher hace
   `tee`. El motor hace `fopen("log.txt","w")` y sus líneas INFO
   quedaban truncadas/sobrescritas por tee. Ahora
   `--log-file=engine.log` y el launcher vuelca `engine.log` en
   `log.txt` tras cada intento (o dice que no existe: murió antes
   de inicializar el log del motor).

Además, orden de intentos nuevo por evidencia: 1) SDL con la EGL
real del firmware (sin `SDL_VIDEO_EGL_DRIVER` wrapper; gl4es solo
como `SDL_VIDEO_GL_DRIVER` + `LIBGL_EGL/GLES` absolutos), modo FB
del CFW, `SDL_VIDEODRIVER=mali` explícito solo en Knulli sin
`/dev/dri`; 2) patrón clásico PortMaster con wrapper EGL de gl4es;
3) `LIBGL_FB=1` con EGL del sistema; 4) GBM solo con
`/dev/dri/card0`. Diagnóstico: `LIBGL_LOG=1`, `LIBGL_DEBUG=1`,
`LIBGL_LOGSHADERERROR=1`, env efectiva impresa antes de cada exec,
`--log-level=debug`, `ulimit -c unlimited` y listado de cores.

Anura pide contexto OpenGL 2.1 compatibilidad
(`WindowManager.cpp`: request 2.1, `glewInit()` en
`DisplayDeviceOGL::init`), territorio gl4es; GLEW solo necesita
`glXGetClientString/glXGetProcAddressARB/glXQueryVersion`, que
gl4es exporta.

Sin probar en RG real: QEMU no prueba el Mali fbdev. Si v1.2
falla, el log ya debe decir en qué intento y con qué env, y
`engine.log` dónde llegó el motor.

Entregables v1.2: `frogatto-v1.2.zip` (508.261.377 bytes,
SHA-256 `bcad1fb4c60c1f66b1a2c542cb512726c32932160c65c129fe7783d7e3fb7ec7`)
y parche `frogatto-v1.1-a-v1.2-parche.zip` (156.565 bytes, 5 ficheros:
`Frogatto.sh`, `README.md`, `port.json`, `frogatto/master-config.cfg`,
`frogatto/libs.aarch64/libGLU.so.1`; SHA-256
`6f9092b646db4125efa1aa2d305bde7cb0aada2402bcbd250ce47dd12e1f5cb8`),
para descomprimir encima de `ports/` sobrescribiendo. El parche no
borra `frogatto/gl4es.aarch64/libOpenGL.so.0` de una instalación
v1.1: queda huérfano e inofensivo, se puede borrar a mano.
Verificación: `bash -n`, `unzip -t` en ambos, cero symlinks,
ejecutables en el zip, cover en `./frogatto/cover.png`, y QEMU
aarch64 arranca el motor con el GLU nuevo (gl4es inicializa y Anura
lee `master-config.cfg` con `--log-file=engine.log`).

### v1.3 (19-12-2026): v1.2 arranca el motor y muere creando la ventana GL

Log real v1.2 (RG40XX H, Knulli Firefly): el motor ya arranca,
carga config/módulo y llega a `Initializing fullscreen window:
{"renderer":"opengl","width":640,"height":480,...}`. Ahí muere:
segfault 139 con EGL del sistema (LIBGL_FB=2 y =1) y aserción
`WindowManager.cpp:264 Could not create window ... wnd_flags=12291`
(134) con el wrapper EGL de gl4es. `LD_LIBRARY_PATH` ya limpio,
sin banner de gl4es pese a `LIBGL_LOG=1`.

Causa, leyendo Anura: `main.cpp` fija hint `renderer=opengl` (el
único DisplayDevice registrado; la rama `DISPLAY_DEVICE_OPENGLES`
de `WindowManager.cpp` está muerta, ningún device la devuelve) y
`SDLWindow` pide por defecto contexto desktop OpenGL 2.1
compatibility (`SDL_GL_CONTEXT_PROFILE_COMPATIBILITY`, depth 24,
stencil 8, RGBA8888), `SDL_CreateWindow(OPENGL|FULLSCREEN_DESKTOP|
ALLOW_HIGHDPI)`, `ImGui_ImplSdlGL3_Init` antes de comprobar la
ventana, `SDL_GL_CreateContext`, `DisplayDeviceOpenGL::init` con
`glewInit()`. El blob Mali fbdev del H700 solo crea contextos
GLES (el driver SDL `mali` de Knulli/Batocera es GLES; eglBindAPI
desktop no existe en ese blob), así que pedir compat 2.1 deja
SDL/gl4es desincronizados: con el wrapper ni se crea la ventana y
con la EGL real el crash llega sin log, agravado porque
`DisplayDeviceOGL::init` construía `std::string` desde un posible
`glGetString` nulo y abortaba si `glewInit` devolvía error (en
contexto ES GLEW suele dar GL_INVALID_ENUM aunque cargue).

Arreglo v1.3 (`work/patches/03-gl-es-profile-diag.patch`, también
en `frogatto/licenses/portmaster.patch`):

- `FROGATTO_GL_PROFILE=es|compat` en `SDLWindow`: `es` pide
  perfil ES 2.0 (lo que el Mali sí crea; gl4es traduce las
  llamadas desktop de Anura/GLEW sobre ese contexto, caso que
  gl4es documenta como usable con SDL2), `compat` conserva el
  2.1 upstream para KMS/Mesa.
- Log paso a paso con `SDL_GetError`: ventana, contexto, atributos
  obtenidos, init/print/clear/swap; ImGui se inicializa después de
  comprobar la ventana, no antes.
- `DisplayDeviceOGL::init`: strings GL con null-check antes y
  después de `glewInit`, error de GLEW registrado sin abortar,
  extensiones y parseo de versión ES ("OpenGL ES 3.2...") seguros.
- Mini test `frogatto/gltest.aarch64` (`work/gltest.c`, solo SDL2
  del CFW): el launcher lo corre con el mismo entorno antes de
  cada intento y loguea driver, ventana, contexto, versión/renderer
  GL y swap, para saber qué combinación crea contexto en cada CFW.
- Intentos: 1) ES2 + EGL sistema, FB del CFW; 2) ES2 + wrapper
  gl4es; 3) compat 2.1 + wrapper (patrón PortMaster clásico);
  4) ES2 + FB=1; 5) GBM solo con `/dev/dri/card0`.

Verificación: recompilación ARM incremental (2 objetos + enlace),
strip, patchelf NEEDED libOpenGL/libGLX -> libGL.so.1 y RUNPATH
`$ORIGIN/gl4es.aarch64:$ORIGIN/libs.aarch64`; gltest bajo QEMU con
vídeo dummy carga y loguea el fallo esperado (dummy no tiene GL).
Zips: `unzip -t`, cero symlinks, sin logs, ejecutables en el zip,
cover en `./frogatto/cover.png`, `bash -n`, port.json v1.3
(version=2 de esquema). QEMU no prueba el Mali fbdev: falta la RG.

Entregables v1.3: `frogatto-v1.3.zip` (508.268.698 bytes, SHA-256
`e09a9525b5173a27e18e000a8483fb8ec2012fb92a98a538de9ff7067ef52913`)
y parche `frogatto-v1.2-a-v1.3-parche.zip` (6.379.204 bytes,
6 ficheros: `Frogatto.sh`, `README.md`, `port.json`,
`frogatto/frogatto.aarch64`, `frogatto/gltest.aarch64`,
`frogatto/licenses/portmaster.patch`; SHA-256
`6de748e3ad1328ce9cfb550c7006422b791b3c55d376f4f120ff7f1bfac34b39`),
para descomprimir encima de `ports/` sobrescribiendo.

### v1.4 (19-12-2026): ventana/contexto OK, muere el shader blur7

Log real v1.3 (RG40XX H, Knulli Firefly): el intento 2 (ES2 +
wrapper EGL de gl4es, `LIBGL_FB=2`, `SDL_VIDEODRIVER=mali`) crea
ventana y contexto en Mali-G31 (`GL_VERSION=2.1 gl4es wrapper
1.1.7`), gltest hace el primer clear/swap OK y el motor compila
shaders hasta `blur7_fs`, donde aborta:
`S0001: Type mismatch in arithmetic operation between 'vec2' and
'int'` en `step_offset * (index - 7)`. GLSL de escritorio acepta
`vec * int`; GLSL ES 1.00 (a lo que gl4es convierte `#version 120`)
no. Los intentos con EGL del sistema segfaultaron en gltest y en
el juego antes de ventana, así que el wrapper es la vía buena en
este firmware.

Correcciones v1.4 (`work/patches/04-glsl-es-shaders.patch`, también
añadido a `frogatto/licenses/portmaster.patch`):

- `step_offset * float(index - 7)` en los tres generadores de blur
  de `src/kre/ShadersOGL.cpp`: `blur7_fs`, el blur de `filter_fs` y
  `createGaussianShader` (`float(index - radius)`).
- Auditoría del resto de shaders del motor y de datos buscando
  int en aritmética float: `pow(y, 1/2.4)` -> `1.0/2.4` en
  `filter_fs`; font shader `color.a > 0`/`= 255` -> `0.0`/`1.0`;
  en `data/shaders.cfg` (Anura) literales `const float = 800` etc.,
  divisiones `/2` y constructores `vec4(...,1)`/`vec3(1,1,1)` a
  float; en `modules/frogatto4/data/shaders.cfg` medias `)/2;` y
  `)/4;` de los líquidos, `vec4(...,1)` y `1-fb_color[...]` a
  float. El código FFL de esos .cfg no se tocó.
- Launcher: intento 1 pasa a ser ES2 + wrapper EGL de gl4es (el
  que creó contexto en la RG), intento 2 EGL del sistema; gltest
  corre con el entorno de cada intento, como antes.
- Binario ARM recompilado incremental (1 objeto + enlace), strip,
  patchelf NEEDED `libOpenGL.so.0`/`libGLX.so.0` -> `libGL.so.1` y
  RUNPATH `$ORIGIN/gl4es.aarch64:$ORIGIN/libs.aarch64`.

Verificación: `bash -n`, `unzip -t` en ambos zips, cero symlinks,
sin logs, ejecutables dentro del zip, cover en
`./frogatto/cover.png`, port.json v1.4 (version=2 de esquema),
`strings` confirma `float(index - 7)` en el binario. Sin probar:
RG real (siguiente shader que compile tras blur7, título, partida,
rendimiento, audio), ROCKNIX.

### v1.5 (19-12-2026): pasa blur7, muere alphaizer (MRT)

Log real v1.4 (RG40XX H, Knulli Firefly): el intento 1 (ES2 +
wrapper EGL de gl4es) crea contexto Mali-G31, compila los shaders
hasta pasar `blur7_fs` y aborta en `alphaizer_fs`:
`S0020: Array subscript too big` línea 14. Causa: ese shader
escribía `gl_FragData[0]` y `gl_FragData[1]` (MRT, dos draw
buffers); el GLES2 del Mali-G31 solo expone un draw buffer, así
que el subíndice 1 no existe. Su único uso en el motor era el
drop-shadow CSS, código comentado en `xhtml_box.cpp`, pero los
shaders builtin se compilan todos al arrancar.

Correcciones v1.5 (`work/patches/05-glsl-es-alphaizer-audit.patch`,
también añadido a `frogatto/licenses/portmaster.patch`):

- `alphaizer_fs`: una sola salida `gl_FragColor = vec4(1,1,1,a)`.
- Auditoría completa de shaders: extractor
  `work/validate-shaders.py` saca los 59 shaders (26 builtin del
  motor en `ShadersOGL.cpp` + 33 de `data/shaders.cfg` de Anura y
  del módulo Frogatto), los convierte como gl4es (`#version 100`,
  precisión highp) y `work/glvalidate.c` los compila en un
  contexto GLES2 real de Mesa/llvmpipe bajo Xvfb. Resultado tras
  los arreglos: 58/59 OK; el único fallo es `font_shader_vs_layout`
  (layout locations), que solo se usa si hay
  `GL_ARB_explicit_attrib_location` + GL 3.2, ausentes en gl4es/Mali.
- Fallos cazados por la auditoría antes que en la RG y corregidos:
  constructores de array `float[](...)[water_type]` en los shaders
  de líquidos (normal y LOW_END) -> cadena ternaria por
  `water_type`; `vec3(0)` y `blur_coefficients[i]*2` -> float;
  `(1-fb_color[0])` -> `1.0-` en shadow; globales no constantes de
  marching_ants movidas dentro de `main()` (GLSL ES exige
  inicializadores globales constantes).
- Binario ARM recompilado incremental, strip, patchelf NEEDED
  `libOpenGL.so.0`/`libGLX.so.0` -> `libGL.so.1` y RUNPATH
  `$ORIGIN/gl4es.aarch64:$ORIGIN/libs.aarch64`; `strings` confirma
  que ya no queda `gl_FragData` en el binario.

Verificación: validación GLSL ES 58/59 en Mesa (el fallo restante
no se usa en este stack), `bash -n`, `unzip -t` en ambos zips,
cero symlinks, sin logs, ejecutables dentro del zip, cover en
`./frogatto/cover.png`, port.json v1.5 (version=2 de esquema).
Sin probar: RG real (título, partida, rendimiento, audio),
ROCKNIX. Mesa no es el compilador del Mali: puede quedar algún
shader que el blob rechace por límites de uniforms/varyings.

Entregables v1.5: `frogatto-v1.5.zip` (508.659.089 bytes,
SHA-256 `9c7190e5ac57c3d012e2f130476f4d45e8401a2c4409c3fa4c641ac0d76c3ce3`)
y parche `frogatto-v1.4-a-v1.5-parche.zip` (6.388.336 bytes,
6 ficheros, SHA-256
`4ee67e26e13dc3429ab72ac5383fa2cadf0c67fa66ffa95038089d22436adc3f`),
para descomprimir encima de `ports/` sobrescribiendo.

### v1.6 (19-12-2026): pasa alphaizer, muere background_blur_hor

Log real v1.5 (RG40XX H, Knulli Firefly,
`~/workspace/user/files/log-b3076a90.txt`): el intento 1 (ES2 +
wrapper EGL de gl4es) crea contexto Mali-G31, compila los shaders
builtin y los del módulo gui hasta `background_blur`, y aborta en
`background_blur_hor_fs` con `L0001: Expected token ';', found '='`
línea 21. Causa: ese shader (y su gemelo `background_blur_ver`, en
`modules/gui/data/shaders/blur.cfg`) declaraba
`float gaussian[9] = float[](0.06, ...)` y lo indexaba con un
contador `gaussian[index]` dentro de un `for(float x = ...)`:
constructores de array, inicializadores de array local, indexado
dinámico y contador float son todos inválidos en GLSL ES 1.00.

Por qué no lo cazó la auditoría v1.5: `work/validate-shaders.py`
solo extraía los shaders builtin de `ShadersOGL.cpp` y los dos
`data/shaders.cfg` (Anura y módulo Frogatto); `blur.cfg` vive en
`modules/gui/data/shaders/` y nunca entró en la lista. Mesa sí
rechaza el shader original (`array constructors forbidden in GLSL
ES 1.00`), así que no era un problema del validador sino de
cobertura del extractor.

Correcciones v1.6 (`work/patches/06-glsl-es-blur-audit.patch`,
también añadido a `frogatto/licenses/portmaster.patch`; solo datos,
sin recompilar el binario):

- `background_blur_hor`/`_ver` desenrollados: 9 muestras con pesos
  constantes (0.06…0.16…0.06) y `step = u_blend_factor/area_*`,
  sin arrays ni loops. `background_blur` (blur9): `vec2(...,0)` ->
  `0.0`.
- Extractor reforzado: escanea todos los `.cfg`/`.gl` de
  `package/frogatto/{data,modules}` (83 shaders en total con los
  builtin) y añade chequeos textuales estrictos ES 1.00
  (constructores/inicializadores de array, `gl_FragData[1..]`,
  contador float, indexado dinámico de arrays locales fuera de
  variable de bucle). El shader original falla en Mesa y en el
  chequeo estricto; el corregido pasa ambos.
- Fallos que la nueva cobertura cazó antes que la RG y corregidos:
  `whitewater_controller` (aritmética `*50`, `/20`, `*2-1`, `/200`,
  `vec4(0,...)`), `ant_highlight` de ability_display
  (inicializadores de uniform -> `show_ants` sin inicializar porque
  lo pone el juego, `line_size`/`line_offset`/`speed` a `const`,
  ternaria y `1-mod` a float), `tree_seaside3` (`10*.../60`),
  ejemplo `shader_example_distort` (`*= 2`) y los `.gl` heredados
  de `data/shaders/` (fixed-function `gl_TexCoord`/`gl_Color`/
  `ftransform()` -> atributos/varyings estilo Anura; no se
  referencian desde ningún cfg).
- Líquidos (`liquid` y `liquid_LOW_END_SYSTEM`): el indexado de
  arrays uniform con variable no-bucle (`u_water_tex_dim[water_type]`,
  `u_water_tex_speed[water_type]`, `u_water_type[water_index]` tras
  el `break`) pasa a ternarias con índices constantes y a capturar
  `water_type` dentro del bucle de búsqueda; `wind_distort`:
  `n != 2` -> `n < 2`. Queda como riesgo residual el array local
  `blur_coefficients[33]` indexado por variable de bucle, que Mesa
  acepta y el patrón uniform-equivalente ya compiló en el Mali
  (blur7), pero no está probado en consola.

Validación: 83 shaders extraídos, chequeo estricto 0 fallos,
compilación Mesa GLES2 82/83 OK; el único fallo es
`font_shader_vs_layout` (layout locations), que solo se usa con
`GL_ARB_explicit_attrib_location` + GL 3.2, ausentes en
gl4es/Mali. `bash -n`, `unzip -t` en ambos zips, cero symlinks,
sin logs, ejecutables dentro del zip, cover en
`./frogatto/cover.png`, port.json v1.6 (version=2 de esquema).
Sin probar: RG real (siguiente shader tras el blur, título,
partida, rendimiento, audio) y ROCKNIX.

Entregables v1.6: `frogatto-v1.6.zip` (508.662.862 bytes,
SHA-256 `662ce29794406d0000bed5cd2fadaf1c6763bcd2d7e00b7120ac8b66e4304a1c`)
y parche `frogatto-v1.5-a-v1.6-parche.zip` (34.140 bytes, 12
ficheros, SHA-256
`a3226fe35acf2cc1741971f43d3780159667d97be3688ee2bc007a1616d83a4a`),
para descomprimir encima de `ports/` sobrescribiendo.

## v1.7 (19-12-2026): entorno Knulli forzado

Fallo real v1.6 en la RG (log-3f4cff9f.txt): vibró, pantalla
negra, amago de música, cargó shaders/texturas/HUD y segfault 139
tras `gui/hud4.png`. Causa: esa vez `libgl_knulli.txt` no encontró
`glxinfo` y cayó a `LIBGL_FB=4` (GBM); además existía
`/dev/dri/card0` (creado 09:24), así que la condición
`[ ! -e /dev/dri/card0 ] && knulli` ya no puso
`SDL_VIDEODRIVER=mali`. gl4es GBM quedó deshabilitado y el
renderer fue "unknown". En v1.3-v1.5, `LIBGL_FB=2` +
`SDL_VIDEODRIVER=mali` sí creó contexto Mali-G31 real.

Arreglo v1.7 (solo launcher/README/port.json, sin recompilar):
si `CFW_NAME=knulli`, forzar `LIBGL_ES=2`, `LIBGL_FB=2`,
`SDL_VIDEODRIVER=mali` y drivers SDL a gl4es por ruta absoluta,
ignorando la detección de libgl y `/dev/dri`; intento 1 ES2 +
wrapper gl4es. ROCKNIX mantiene modo libgl/kmsdrm del CFW y GBM
solo como intento posterior con `/dev/dri/card0`. Diagnóstico
actualizado a v1.7 (decía v1.4); cada intento loguea duración,
últimos recursos cargados y últimas líneas, con
`LIBGL_DEBUG=1`/`LIBGL_STACKTRACE=1` ya activos; un run con
"unknown renderer" ahora sí pasa al siguiente intento aunque
hubiera creado canvas.

Validación: `bash -n`, `unzip -t` en ambos zips, cero symlinks,
sin logs, ejecutables dentro del zip, cover en raíz y
`./frogatto/cover.png`, port.json v1.7 (version=2 de esquema).
Sin probar: RG real (título/partida/rendimiento/audio tras forzar
FB=2+mali; si el segfault tras hud4 era otro recurso, el log
nuevo dirá el último cargado) y ROCKNIX.

Entregables v1.7: `frogatto-v1.7.zip` (SHA-256
`e6c1c33afab9e0781b78837db0e64b9b79db833594c033afe689db453a9bfdcc`)
y parche `frogatto-v1.6-a-v1.7-parche.zip` (3 ficheros, SHA-256
`12f44252c963d5757842729a3f8d6c0d1624ebb1ae4d2b8ab6a9dd582250e093`),
para descomprimir encima de `ports/` sobrescribiendo.

## v1.8 (19-12-2026): ¡funciona en RG real! Botones Nintendo

La v1.7 **arrancó y funcionó en la RG40XX H de Smok**
(Knulli, 2026-12-19, "funcionoo"): primer arranque real del
port tras forzar `LIBGL_FB=2` + `SDL_VIDEODRIVER=mali` en
Knulli. Único pero reportado: la B saltaba y la A era la
lengua, al revés de lo que dice el README; a Smok le valía
pero para publicarlo en su Telegram había que cambiarlo.

Causa: el mapping que exporta PortMaster/CFW en
`$sdl_controllerconfig` es posicional tipo Xbox (SDL A =
botón inferior) y las etiquetas físicas de la RG son
Nintendo (A derecha, B abajo, X arriba, Y izquierda). Anura
liga confirm/salto a `SDL_CONTROLLER_BUTTON_A` y
cancel/lengua a `SDL_CONTROLLER_BUTTON_B`
(`data/controls.cfg`), ataque a SDL Y y correr a SDL X, así
que todo el rombo salía cruzado: B saltaba, A lengua, X
ataque, Y correr.

Arreglo v1.8 (solo launcher/README/port.json, sin
recompilar, mismo truco que Knytt Classic v1.7): el launcher
toma `$sdl_controllerconfig`, le intercambia `a<->b` y
`x<->y` con awk y exporta el resultado como
`SDL_GAMECONTROLLERCONFIG` (logueado en `log.txt`). Resultado
esperado: A salta/confirma, B lengua/cancela, Y ataque, X
corre, Start menú, Select+Start salir. Reversión: crear el
archivo vacío `frogatto/conf/no-swap-buttons` (mando tipo
Xbox o preferencia personal). Awk probado con mapping
sintético (`a:b1,b:b0,x:b3,y:b2` → `a:b0,b:b1,x:b2,y:b3`).

Validación: `bash -n`, `unzip -t` en ambos zips, cero
symlinks, sin logs, ejecutables dentro del zip, cover en
raíz y `./frogatto/cover.png` (gameinfo.xml apunta ahí),
port.json v1.8 (version=2 de esquema). Sin probar: el cambio
de botones en RG real y ROCKNIX.

Entregables v1.8: `frogatto-v1.8.zip` (~486 MB, SHA-256
`421cff56fb7c10744c553c7c48cfc6bbe861ba90129fc55e5f49c16e131996e7`)
y parche `frogatto-v1.7-a-v1.8-parche.zip` (3 ficheros,
~11 KB, SHA-256
`c844742105cbfce7fa44ea202355e40e91139942d5a6373ad9211efc2140ad19`),
para descomprimir encima de `ports/` sobrescribiendo (no va
por autoinstall; el completo sí).

## v1.9: pase de rendimiento (2026-12-19)

Contexto: v1.7 funciona en la RG real de Smok, v1.8 corrige
los botones (pendiente de confirmar en RG), y Smok nota que
va "un pelín lento". Sin recompilar: solo
launcher/README/port.json.

Diagnóstico del coste evitable: el build de diagnóstico
seguía activo en uso normal. `--log-level=debug` hacía que
Anura escribiera con `fprintf`+`fflush` por línea
(`main.cpp: log_data`) una línea `LOG_DEBUG` por textura/
paleta (`surface_palette.cpp:205`) a `engine.log` en la SD;
`LIBGL_LOG=1`/`LIBGL_DEBUG=1`/`LIBGL_LOGSHADERERROR=1` hacían
narrar a gl4es; y cada arranque corría `gltest`, el
`loader --list` y listados de dispositivos/librerías.

Cambios v1.9:

- Modo normal silencioso: `--log-level=info` (conserva la
  línea `canvas size` que usa `died_before_window`, elimina la
  inundación debug), logging gl4es apagado
  (`LIBGL_LOG/DEBUG/LOGSHADERERROR=0`, `LIBGL_NOBANNER=1`),
  sin gltest ni listados. Diagnóstico completo automático en
  los reintentos (intento 1 muere antes de ventana →
  `enable_debug` reactiva todo para los intentos 2+) o manual
  con el archivo vacío `frogatto/conf/debug-on`.
- `--low-end-system=true`: interruptor propio del módulo
  (`PREF_BOOL(low_end_system)` en `formula_constants.cpp`,
  accesible como argumento genérico `--low-end-system=true`
  porque `preferences::parse_arg` mapea guiones a guiones
  bajos sobre las preferencias registradas). En este módulo
  solo lo leen el shader de líquidos
  (`liquid_LOW_END_SYSTEM`, más barato), la espuma
  (`whitewater_controller`, menos segmentos) y
  `data/shaders.cfg`. Pérdida visual: líquidos/espuma más
  simples. Reversible con `frogatto/conf/no-low-end`.
- gl4es (opciones documentadas en su `USAGE.md`):
  `LIBGL_BATCH=1` (fusiona `glDraw*` pequeños consecutivos con
  el mismo estado; Anura emite muchos dibujos de sprite
  pequeños), `LIBGL_NOERROR=1` (`glGetError` siempre
  `GL_NOERROR`), `LIBGL_RECYCLEFBO=1` (recicla FBO en vez de
  borrar/crear). No se tocó `LIBGL_NOTEXARRAY` (su propio
  aviso: los shaders con arrays indexados pueden dejar de
  compilar) ni `LIBGL_MIPMAP`/`LIBGL_SHRINK` (calidad de
  textura, ganancia dudosa a 640×480).
- Vsync sin cambios, con motivo: `module.cfg` pide
  `--vsync=1 --set-fps=60`; Anura ya pide a SDL
  late-swap-tear (`SDL_GL_SetSwapInterval(-1)`, fallback 1,
  `main.cpp:1007`) y con vsync su ritmo apunta a
  `ahora+16ms` (`level_runner.cpp:1038`), así que un frame
  lento no entra en espiral de recuperación. Vsync fuera
  daría tearing en el panel fbdev/Mali. Queda como
  comparación opt-in: archivo vacío `frogatto/conf/no-vsync`
  añade `--vsync=0` (los argumentos del launcher van tras los
  del módulo, que se insertan tras `--module=`, y pisan).
- Ventana virtual 800×600 sin cambios, con motivo: es el área
  de vista diseñada del módulo (lo que se ve del nivel, HUD),
  ya escalada al lienzo real 640×480; bajarla a 640×480
  recortaría la vista, no ahorraría fill rate.
- Medición: archivo vacío `frogatto/conf/show-fps` añade
  `--fps` (contador FPS en pantalla del propio Anura,
  `preferences.cpp`); `frogatto/conf/textures16` añade
  `--textures16` (texturas 16bpp, mitad de ancho de banda,
  posible banding) como comparación opt-in. La duración del
  intento sigue en `log.txt`.

Validación: argumentos nuevos aceptados por el binario host
x86_64 (`--low-end-system=true --fps --log-level=info`, sin
assert de preferencia desconocida), `bash -n`, `unzip -t` en
ambos zips, cero symlinks, sin logs, ejecutables dentro del
zip, cover en raíz y `./frogatto/cover.png`, port.json v1.9
(version=2 de esquema). Sin probar: efecto en RG real
(fluidez, tearing con no-vsync, banding con textures16) y
ROCKNIX.

Entregables v1.9: `frogatto-v1.9.zip` (~486 MB, SHA-256
`f43cb0d3162b53ea91dded12301aaddffd5270a07735c7bb0cf6222370bd843e`)
y parche `frogatto-v1.8-a-v1.9-parche.zip` (3 ficheros,
~13 KB, SHA-256
`33386ecb641e6b052b2dac56c0541e731db993805b11546fecdbb236ed5e66f3`),
para descomprimir encima de `ports/` sobrescribiendo (no va
por autoinstall; el completo sí).


## v1.9 rompió el arranque / v2.0 (2026-12-19)

La v1.9 (pase de rendimiento) no arrancó en la RG real de
Smok: intento 1 ES2+wrapper gl4es, contexto Mali-G31, canvas
640x480, nivel cargado y segfault 139 a los 39 s, al llegar a
los primeros frames (`log-3a290807.txt`). Sospechosos, en orden:
`LIBGL_BATCH=1` (fusiona dibujos pequeños; el crash es en la
ruta de dibujo, tras cargar nivel), `LIBGL_RECYCLEFBO=1`,
`--low-end-system=true` (variante del shader de líquidos) y
`LIBGL_NOERROR=1`. `--log-level=info` no puede tumbar el render.

La v2.0 hace bisect conservador: vuelve al comportamiento v1.8
que funcionaba, conserva solo lo seguro (log info, sin gltest ni
listados en cada arranque; diagnóstico completo en reintentos o
con `conf/debug-on`) y deja BATCH/NOERROR/RECYCLEFBO/low-end
como opt-in con archivos vacíos en `frogatto/conf/`:
`libgl-batch`, `libgl-noerror`, `libgl-recyclefbo`, `low-end`,
para activarlos de uno en uno y encontrar el culpable.

- Completo: `frogatto-v2.0.zip` SHA-256
  `3af73b4d7e21e02380b78b9bf12f76b7d5e9a453439134d690d37baa779aa1c4`
- Parche v1.9→v2.0: `frogatto-v1.9-a-v2.0-parche.zip` SHA-256
  `ed8bd0b5432e0a5bb559421075481b8b9af5f3e34ce8de61023a4ca06e202799`
- Sin probar en RG real: arranque, botones y fluidez.

## v2.1 (19-12-2026): Knulli viejo sin GLIBCXX_3.4.32

- Fallo real: en la RG35XX H Plus de un amigo de Smok (Knulli
  más viejo, uname BATOCERA) la v2.0 ni arrancaba:
  `/usr/lib/libstdc++.so.6: version GLIBCXX_3.4.32 not found` en
  todos los intentos. En la RG40XX H de Smok (Firefly) sí.
- Arreglo: `libstdc++.so.6` (6.0.33, GLIBCXX hasta 3.4.33) y
  `libgcc_s.so.1` aarch64 de Ubuntu noble empaquetadas en
  `libs.aarch64/` (copias reales, licencia GPL-3.0 + GCC Runtime
  Library Exception en `licenses/`); `LD_LIBRARY_PATH` ya ponía
  esa carpeta primero, así que el loader las coge antes que las
  del sistema en cualquier firmware.
- Auditoría de símbolos: binario GLIBCXX máx 3.4.32 / GLIBC máx
  2.38; libs empaquetadas GLIBCXX máx 3.4.29. El shim
  `libfrogatto-compat.so` no cubría `__isoc23_strtoll`,
  `__isoc23_wcstol` (2.38), `arc4random(_buf)` (2.36, lo piden
  libexpat y la libstdc++ nueva), `hypot` (2.35) ni
  `_dl_find_object` (2.35, libgcc_s nueva): añadidos todos
  (`work/glibc-compat.c`), `_dl_find_object` devuelve -1 y
  libgcc cae a dl_iterate_phdr.
- Completo: `frogatto-v2.1.zip` SHA-256
  `abcd310e6f592d329bfafc49af02e22dbedd5b19f128de1ff731c5530bd6b7c5`
- Parche v2.0→v2.1: `frogatto-v2.0-a-v2.1-parche.zip` (~920 KB,
  8 ficheros) SHA-256
  `18afd65a66d930a036e5a2db69fc281242ed169abe1d5920fe4f5e5686150148`
- Sin probar en RG real: arranque en la RG35XX H Plus del amigo
  y que la libstdc++ propia no rompa el Firefly de Smok.

## v2.3 (20-12-2026): la v2.1/v2.2 rompió el arranque en Firefly

- Fallo real: Smok probó el parche v2.0→v2.2 en su RG
  (Knulli Firefly, donde la v2.0 iba a 37-42 fps) y crasheó:
  abort 134 en los 4 intentos tras cargar el módulo
  (`EXPAND DATA PATHS`), antes de ventana y de `engine.log`;
  gltest de reintento segfault con EGL del sistema (ya conocido
  desde v1.3) y `Can't create EGL window surface` en compat.
  Log: `log-7c2c8dd2.txt`. El otro log (ROCKNIX,
  `log_otro.txt`: `glxinfo: /usr/lib/libGL.so.1: file too short`,
  `cat: invalid option -- 's'` de BusyBox y una descarga curl de
  PortMaster) es de los scripts de PortMaster/firmware, no del
  launcher; ROCKNIX sigue sin confirmar en hardware.
- Diagnóstico por diff de zips: v2.0→v2.1 solo cambió runtime
  (launcher idéntico salvo la cadena de versión): libstdc++.so.6
  6.0.33 + libgcc_s.so.1 de Ubuntu noble en `libs.aarch64/`
  (primera en `LD_LIBRARY_PATH`, tapando el runtime C++ del
  firmware para juego, SDL/blob Mali y helpers) y shim glibc
  ampliado (`__isoc23_strtoll/wcstol`, `arc4random(_buf)`,
  `hypot`, `_dl_find_object` interpuestos por LD_PRELOAD).
  v2.1→v2.2 solo añadió la traducción. Forzar un runtime C++
  más nuevo en un firmware que ya cumple (GLIBCXX_3.4.32
  presente en Firefly) es la regresión; el abort temprano, antes
  de ventana, apunta a ese runtime/shim y no a gl4es (el env
  Knulli LIBGL_FB=2 + mali era el correcto y el de la v2.0).
- Arreglo v2.3: selección condicional en el launcher. Sonda la
  libstdc++ del firmware (rutas de sistema + `ldconfig -p`) en
  busca de `GLIBCXX_3.4.32`. Si está: ruta exacta v2.0 (runtime
  del sistema + shim original v2.0, bytes idénticos). Si no
  está (Knulli viejo): runtime empaquetado desde
  `libs.aarch64/cxx-compat/` (fuera de la ruta por defecto) +
  shim ampliado `libfrogatto-compat-ext.so`. El log imprime
  `C++ runtime: SYSTEM/BUNDLED`. Overrides de prueba:
  `conf/force-bundled-cxx`, `conf/force-system-cxx`. Al arrancar
  borra/mueve copias v2.1/v2.2 que queden en `libs.aarch64/`
  raíz, porque un parche descomprimido encima no puede borrar
  archivos y esas copias volverían a tapar al sistema.
  `port.json` pasa a `"version": 4` (esquema PortMaster).
  Traducción 100% y botones Nintendo intactos (es.po y binario
  sin cambios respecto a v2.2).
- Verificado en host: `bash -n`, simulación del parche sobre
  instalación v2.2 (limpieza de copias raíz + modo SYSTEM con
  shim v2.0; modo BUNDLED con shim ext), `unzip -t` de los tres
  zips, cero symlinks, layout/cover/gameinfo, diff v2.2→v2.3
  solo en launcher/README/port.json/shim y movimiento de libs
  C++ a `cxx-compat/`, auditoría GLIBC máx 2.38 / GLIBCXX
  3.4.32 del binario. Sin probar en RG real: Firefly debe
  volver al comportamiento v2.0; Knulli viejo sigue pendiente
  del log del amigo.
- Completo: `frogatto-v2.3.zip` SHA-256
  `bfaaeb187a5cc312b6b5cde065b5ec1cff1d0c171169e76116aa0fcb3fdb018f`
- Parche v2.0→v2.3: `frogatto-v2.0-a-v2.3-parche.zip` (1,1 MB,
  incluye traducción) SHA-256
  `1a0d809e7fd651ab36d0f450d656d02bd9eb361b0f268921ed12ad88948f6ab2`
- Parche v2.2→v2.3: `frogatto-v2.2-a-v2.3-parche.zip` (920 KB)
  SHA-256
  `65c318b23f35b2db2685778dbd8d90163a8e19994c9957cec081571cc5bf1097`
- Ojo: Warmux v1.1 lleva el mismo patrón v2.1 (libstdc++/
  libgcc_s en raíz de libs + shim ampliado) sin probar en
  hardware; aplicarle la misma selección condicional antes de
  publicarlo.

## v2.4 — optimización segura (2026-12-20)

- Contexto: Smok confirma que la v2.3 arranca en su RG, pero
  los bajones de FPS lo hacen poco disfrutable (v2.0: 37-42 fps,
  a veces 50). Objetivo: consolas 1 GB RAM, 4 núcleos
  1,3-1,5 GHz (media 1,5, algunas 1,8).
- Perfil (lectura de código/datos, sin RG): ventana virtual
  800×600 escalada a lienzo 640×480; escena con muchos sprites
  pequeños (draw calls vía gl4es sobre GLES2/Mali fbdev
  LIBGL_FB=2, FBO); shaders de framebuffer a pantalla completa
  por nivel: `identity_op` siempre (fix clipping anura#340,
  añadido en player_controlled.cfg), `liquid` en zonas de agua,
  wind/rain/shadow según nivel, background_blur solo en
  diálogos/menús GUI; partículas cosméticas FFL sin tope
  global; texturas 32bpp por defecto; log info con fflush a SD
  (se mantiene: la lógica de reintentos busca "canvas size");
  audio 44,1 kHz SDL, coste menor. Blur de fondo no es coste
  de gameplay.
- Cambios por defecto (seguros, reversibles, sin recompilar y
  sin opciones de dibujo gl4es, lección v1.9):
  `--low-end-system=true` (shader liquid_LOW_END_SYSTEM +
  whitewater segmentos /3; opt-out `conf/no-low-end`) y
  `--textures16` (mitad ancho de banda/memoria textura;
  opt-out `conf/textures32`; riesgo banding). LIBGL_STACKTRACE
  solo en debug. Vsync se queda (late-swap-tear).
- Opt-in de una en una (`frogatto/conf/`): `show-fps`
  (contador fps/max ms/draw/flip/process/idle), `stable30`
  (`--skip-odd-frames=true`: render 30, lógica 60, además
  quita background blur en diálogos), `no-identity-shader`
  (experimental: launcher copia variante
  `perf/player_controlled.cfg.no-identity` que no añade
  identity_op; sin el archivo restaura `.orig`; riesgo
  artefactos de recorte), `no-vsync`, y gl4es
  `libgl-noerror`/`libgl-recyclefbo`/`libgl-batch` en ese
  orden (batch último, sospechoso v1.9).
- Sin cambios: binario, es.po 100%, runtime C++ condicional
  v2.3, botones Nintendo, shaders.
- Verificado host: bash -n, unzip -t, cero symlinks, diff
  v2.3→v2.4 solo launcher/README/port.json + perf/ (2 cfg).
  Sin probar en RG: ganancia real y banding por confirmar.
- Medición pedida: misma zona/partida, show-fps, 1 min mismo
  recorrido v2.3 vs v2.4 y luego cada opt-in por separado.
- Completo: `frogatto-v2.4.zip` SHA-256
  `d53273a4ddb16556d289514925d172412fc2935c4cb99f4072fc8813c31a5db7`
- Parche v2.3→v2.4: `frogatto-v2.3-a-v2.4-parche.zip` (33 KB)
  SHA-256
  `cd6a2ce134f55fa5ad957bd5a7f3ba08e892f28780c86f2de6fe7d4cea0c5fa9`

## v2.5 — stable30 por defecto (2026-12-20)

- Prueba RG de Smok con v2.4: arranca, ~35 fps frente a
  ~32 antes (mejora pequeña, se nota lento sin muchos
  enemigos, comparado con Retroid a 60). Opt-ins probados de
  uno en uno: `no-identity-shader` apenas mejora (queda
  opt-in experimental, no por defecto); `stable30` da
  28-30 fps (contador 28/60), movimiento menos fluido pero
  muy jugable sin bajones. Decisión: stable30 por defecto,
  camino seguro sin recompilar; recompilación genérica
  (no solo H700/Mali-G31) queda como posible paso futuro.
- Cambio único de comportamiento: launcher pasa de
  `[ -f conf/stable30 ]` a `[ ! -f conf/no-stable30 ]` para
  añadir `--skip-odd-frames=true` (render 30, lógica 60).
  Reversible con archivo vacío `frogatto/conf/no-stable30`;
  el antiguo `conf/stable30` es inocuo. Sin recompilar:
  binario, es.po 100% y shaders intactos.
- Se mantiene todo lo anterior: low-end + texturas16 por
  defecto (opt-outs `conf/no-low-end`, `conf/textures32`),
  runtime C++ condicional v2.3 (sonda GLIBCXX_3.4.32:
  SYSTEM en firmware moderno/Firefly, BUNDLED en Knulli
  viejo), `port.json` `"version": 4`, botones Nintendo
  (revertible `conf/no-swap-buttons`), traducción española
  3.410/3.410.
- Build: `work/v25/build.py` desde `frogatto-v2.4.zip`,
  reemplaza solo Frogatto.sh/README.md/port.json.
- Verificado host: `bash -n`, `unzip -t` completo y parche,
  cero symlinks, layout raíz (Frogatto.sh, cover/screenshot
  PNG, gameinfo.xml, port.json, frogatto/cover.png),
  port.json name frogatto-v2.5.zip version 4. Sin probar en
  RG el zip v2.5 tal cual (el comportamiento stable30 sí,
  vía opt-in en v2.4); pendiente confirmación final de
  Smok, log amigo Knulli viejo (BUNDLED) y ROCKNIX.
- Completo: `frogatto-v2.5.zip` (486 MB) SHA-256
  `ec88162f42598c82468d18e04efa3c2d3d9fda1640dbc3b0822f2e82dc02e9a0`
- Parche v2.4→v2.5: `frogatto-v2.4-a-v2.5-parche.zip`
  (17 KB, solo launcher/README/port.json) SHA-256
  `03e3a81555aa546de937ea0012a74eda4312ed3943b2f399a4b9aae043786bfd`
- Aviso canal: `aviso-canal-frogatto-v2.5.md` con idioma
  100%, stable30, low-end/texturas16, compatibilidad
  runtime condicional, port.json v4, botones Nintendo e
  instrucciones de parche; listo pendiente visto bueno final.
