# Parches Anura → Android (código nativo)

Fecha: 2026-12-19. Base: copia de la fuente ya parcheada para
PortMaster (`portmaster-frogatto/source/anura`, sin `.git`) en
`../anura-src/`. La fuente original no se ha tocado. Todo lo de
abajo está guardado tras `#if defined(__ANDROID__)` o tras los
defines de la build (`ANURA_GLES_VERSION`, `ANURA_NO_IPC`,
`MOBILE_BUILD`), salvo dos excepciones inofensivas en escritorio
(literales `0.0/1.0` en el shader de ImGui y formatos con tamaño en
renderbuffers de voxel).

Actualización 2026-12-19 (tarde): con `../deps/` listo, el juego
completo **compila y enlaza** `libmain.so` arm64-v8a/API 24 — ver
§9 para errores corregidos, verificación del ELF y riesgos que
quedan (nada ejecutado en hardware todavía). Antes de eso ya estaba
verificado:

- `compat/gles_shim.cpp` compila con el NDK r27d en ES3 y en ES2.
- `android_bootstrap.cpp` compila con el NDK y su lógica de
  defaults/env está probada en host con un stub de SDL.
- La transformación de shaders está probada en host (circle_fs con
  `#version 120` + `0.0f`, shader sin versión, con precision previa,
  identificadores tipo `tex1f` no tocados).
- El stub IPC pasa el test unitario original
  `test_local_shared_memory_pipe` en host.
- `cmake` configura con el toolchain del NDK (arm64-v8a, API 24):
  339 `.cpp`, avisos solo por las dependencias que aún no están.
- Chequeo de sintaxis de los ficheros parcheados: todos paran en el
  mismo sitio, `boost/... file not found` (Boost aún no está en
  `deps/`); `imgui_impl_sdl_gl3.cpp` y `shared_memory_pipe.cpp`
  pasan enteros.

## 1. Shim GLES: `compat/GL/glew.h` + `compat/gles_shim.cpp`

Anura incluye `<GL/glew.h>` en 14 ficheros. El shim pone las
cabeceras GLES nativas (`GLES3/gl3.h` por defecto,
`ANURA_GLES_VERSION=2` para ES2) y define lo que el código usa:

- **API GLEW mínima**: `glewInit()=GLEW_OK`,
  `glewIsSupported()=0` (a propósito: su único uso elige el shader
  de fuentes con `layout(location=)`, que no compila en GLSL ES),
  `glewGetErrorString()`.
- **Flags GLEW como macros** con el valor correcto en ES:
  `ARB_framebuffer_object=1` (si no, FBO cae a la rama EXT muerta),
  `EXT_framebuffer_object=0`, `EXT_framebuffer_multisample=1` solo
  en ES3, `EXT_packed_depth_stencil=1`, `EXT_blend_minmax=1`
  (`GL_MIN_EXT/GL_MAX_EXT` → `GL_MIN/GL_MAX`),
  `ARB_explicit_attrib_location=0`.
- **No se define `GL_ARB_vertex_array_object`**: el backend ImGui lo
  usa como guarda para VAO; sin la macro usa el camino sin VAO.
- **Enums desktop** con su valor real (`GL_QUADS`, `GL_POLYGON`,
  `GL_TEXTURE_1D`, `GL_BGRA`, `GL_DOUBLE`, `GL_GEOMETRY_SHADER`…).
  Los que pueden llegar a una llamada viva están interceptados
  antes en el motor (ver §3); el resto solo aparece en `switch` de
  conversión o en editor, y si llegara a GL daría `GL_INVALID_ENUM`
  visible en vez de un valor inventado.
- `GL_EXT_texture_filter_anisotropic` se fuerza a 0: TextureOGL lo
  usa como booleano para consultar la anisotropía máxima y, sin la
  extensión, esa consulta es inválida y el valor queda sin
  inicializar. El juego no necesita anisotropía.

Funciones sin equivalente directo, implementadas de verdad cuando
el camino puede estar vivo:

| Función | Implementación |
|---|---|
| `glMultiDrawArrays` | Bucle exacto de `glDrawArrays` |
| `glTexImage1D` / `glTexSubImage1D` | Textura 2D de alto 1 |
| `glDrawBuffer` | `glDrawBuffers` con `GL_COLOR_ATTACHMENT0` si hay FBO enlazado (caso FboOGL), `GL_BACK` si es el framebuffer por defecto |
| `glVertexAttribI1i/I2i/I3iv` | `glVertexAttribI4i` rellenando `(0,0,1)`; en ES2, degradado a float |
| `glVertexAttrib4ubv` | `glVertexAttrib4f` sin normalizar (semántica desktop) |
| `glMapBuffer` | `glMapBufferRange` en ES3 (el uso real ya no pasa por aquí, ver UniformBuffer) |
| `glGetTexImage` | No-op con log: sin `glGetTexLevelParameteriv` (ES 3.1+) el shim no sabe el tamaño; el único uso está parcheado en TextureOGL vía FBO |

No-op con log (una vez, presupuesto de 32 mensajes):
`glPushMatrix/glPopMatrix/glTranslatef/glColor4ub/glVertexPointer/
glEnableClientState/glDisableClientState/glLineStipple` — solo
editor y caminos muertos (sombra de `draw_scene.cpp`, normal_map,
voxel_*, widget_editor, efecto line-stipple).

En ES2 además: VAO/blit/draw-buffers/teximage3D como stubs con log,
`glRenderbufferStorageMultisample` degradado a renderbuffer normal,
instancing como bucle de draws, `glGetStringi` → `nullptr`.

## 2. Shaders: transformación en `Shader::compile`

`src/kre/ShadersOGL.cpp`, único punto por el que pasan los builtin,
los de `data/shaders.cfg`/módulo y el gaussian generado:

- `#version 120/150/…` → `#version 100`; sin versión se añade 100.
  El fallback que reintentaba con 120..150 queda desactivado en
  Android.
- Fragment sin `precision`: se inyecta
  `precision highp float;` si `GL_FRAGMENT_PRECISION_HIGH`, si no
  `mediump`. **Ojo, desviación del análisis** (que decía mediump):
  el vertex shader tiene highp por defecto y con mediump en
  fragment los `varying` pueden no enlazar en algunos drivers.
  Highp cuesta algo de rendimiento en gama baja; si duele, se puede
  bajar a mediump en los dos lados.
- Sufijo `f` en literales float (`0.0f`) eliminado, sin tocar
  identificadores.
- `#extension GL_ARB_*` eliminado.
- ImGui (`imgui_impl_sdl_gl3.cpp`): precision en su fragment shader
  y `vec4(Position.xy,0.0,1.0)` (GLSL ES no convierte int→float).

Los shaders ya venían auditados a GLSL ES 1.00 del port PortMaster
(sin `gl_FragData`, blur sin arrays dinámicos), así que no ha hecho
falta tocar los `.cfg` de datos.

## 3. Gráficos: contexto, capacidades, primitivas, texturas

- **`kre/WindowManager.cpp`**: en Android perfil ES siempre, sin
  depender de env: ES 3.0 por defecto, ES 2.0 si la build es
  `ANURA_GLES_VERSION=2`. `FROGATTO_GL_PROFILE=es2|es3` fuerza para
  depurar; `compat` se ignora en Android.
- **`kre/DisplayDeviceOGL.cpp`**:
  - Flags de capacidades a `true` en Android (los nombres de
    extensión desktop dan siempre false en ES y
    `glGetString(GL_EXTENSIONS)` es NULL en ES3): blend equation
    separate y FBO siempre; NPOT y UBO solo en ES3.
  - Fuera `glEnable(GL_POINT_SPRITE)` (inválido en ES; el tamaño
    de punto va por `gl_PointSize`).
  - `GL_QUAD_STRIP` → `GL_TRIANGLE_STRIP` (mismo orden de
    vértices), `GL_POLYGON` → `GL_TRIANGLE_FAN` (exacto si es
    convexo; uso real `poly_map`, también en `CanvasOGL`).
  - `GL_QUADS` no indexado: expansión real a dos triángulos por
    quad con array de índices temporal. QUADS indexado/
    instanciado/multi-draw: sin uso conocido (solo llegaría vía
    `draw_mode` de FFL), se dibuja como strip con `LOG_ERROR`.
- **`kre/TextureOGL.cpp`** (la parte con más sustancia):
  - `TEXTURE_1D` → 2D de alto 1 al enlazar; `CLAMP_TO_BORDER` →
    `CLAMP_TO_EDGE` (no es core hasta ES 3.2); fuera
    `GL_TEXTURE_BORDER_COLOR` y `GL_TEXTURE_LOD_BIAS`;
    `BASE/MAX_LEVEL` solo en ES3.
  - **Normalización de formatos** tras el switch desktop, porque
    en GLES `internalformat` debe casar con `format` (ES3) o ser
    igual (ES2), `GL_BGRA/GL_BGR` no existen y
    `GL_UNSIGNED_INT_8_8_8_8_REV` no es tipo válido:
    - RGBA8888/ABGR8888 → `GL_RGBA`+`GL_RGBA8` (ES3) / `GL_RGBA`
      (ES2), `UNSIGNED_BYTE` (el camino principal: SurfaceSDL ya
      convierte las imágenes cargadas a RGBA8888).
    - INDEX8/R8 (paletas y fuentes, el shader lee `.r`) →
      `GL_RED`+`GL_R8` en ES3, `GL_LUMINANCE` en ES2. Antes era
      `GL_RED`+`GL_RGBA`, combo inválido en ES.
    - ARGB8888/BGRA8888/XRGB8888/BGRX8888/BGR24/BGR565 → se suben
      como RGB(A) y se intercambian R/B al muestrear con
      `GL_TEXTURE_SWIZZLE_R/B` (ES3; en ES2 quedan con colores
      R/B cruzados y aviso en log). Formatos X*: alfa forzado a 1
      con `GL_TEXTURE_SWIZZLE_A=GL_ONE`.
    - YV12/IYUV → como R8/LUMINANCE.
    - Formatos raros no normalizados (4444/1555 con REV, RGB332…):
      aviso en log al crear la textura en vez de fallo silencioso.
  - `extractTextureToSurface`: FBO temporal + `glReadPixels` +
    intercambio R/B (equivalente al `GL_BGRA/REV` original).
- **`kre/FboOGL.cpp` / voxel**: renderbuffers con formato con
  tamaño (`GL_RGBA8`, `GL_DEPTH_COMPONENT16`); el `GL_RGBA`/
  `GL_DEPTH_COMPONENT` sin tamaño es inválido en ES.
- **`kre/UniformBufferOGL.cpp`**: `update()` con `glBufferData`
  (antes `glMapBuffer` sobre un buffer ni siquiera asignado).

## 4. Arranque: bootstrap, chdir, argumentos, idioma

`native/android_bootstrap.{hpp,cpp}`, llamado desde `main()` antes
de procesar `--log-file=` (ruta relativa al cwd; el cwd inicial es
`/` y `set_log_file` hace `exit(-1)` si no puede abrir):

1. `SDL_HINT_ANDROID_TRAP_BACK_BUTTON=1`.
2. `chdir` al árbol del juego. Orden: `frogatto_set_game_dir()`
   (para un wrapper JNI de una línea desde Java, documentado en el
   `.hpp`), env `FROGATTO_GAME_DIR`,
   `<externalFilesDir>/game`, `<externalFilesDir>`,
   `<filesDir>/game`, `<filesDir>` — los dos últimos pares solo si
   contienen `data/` + `modules/`; si nada cuadra, chdir al primer
   candidato igualmente y aviso en logcat, para que `engine.log` y
   `.frogatto4/` caigan donde se busca al depurar.
3. Idioma: `FROGATTO_LANG` si está; si no, `LANG=es_ES.UTF-8` solo
   si ni `LANG` ni `LC_ALL` vienen puestos (si Java pone el locale
   real del sistema, gana Java).
4. Defaults delante de los argumentos de Java (Java y el módulo se
   parsean después y ganan), cada uno solo si no viene él o su
   contrario: `--no-compiled --textures32 --autopause
   --fullscreen --no-tests`.
5. Env `FROGATTO_ARGS` al final (gana sobre todo; comillas
   respetadas), para depurar sin recompilar el APK.

Y en el motor:

- **`src/main.cpp`**: fuera el `freopen("stdout.txt"/"stderr.txt")`
  de Android (cwd `/` no escribible). Log a logcat vía `SDL_Log` y
  a `engine.log` si se pasa `--log-file`.
- **`src/preferences.cpp`**: defaults Android corregidos en origen
  (además de los args del bootstrap): `load_compiled_=false`
  (sin `data/compiled/` el arranque abortaba),
  `use_16bpp_textures_=false`, `allow_autopause_=true`.
  `expand_path` ya no revienta si `HOME` no existe.
  La ruta de guardados sigue siendo `.frogatto4/` relativa al cwd
  del juego: queda dentro del árbol extraído y sobrevive si la
  extracción preserva ese directorio al actualizar.
- **`src/joystick.cpp`**: fuera el `#if __ANDROID__` que solo abría
  el joystick 0; se abren todos los mandos presentes (Bluetooth/
  USB) y los nuevos entran por `SDL_CONTROLLERDEVICEADDED`.
  Ojo: el rumble de bienvenida (`start_rumble`, 1 s) puede vibrar
  el teléfono si SDL lo expone como haptic; valorar
  `--start-rumble=false` desde Java.
- **`src/sound.cpp`**: fuera `#include <SDL2/SDL_mixer.h>` (no hay
  ni una llamada `Mix_`; el mezclador es propio con
  `SDL_OpenAudioDevice` + libvorbisfile). SDL_mixer no hace falta.

## 5. Botón atrás y pausa/resume

En `src/input.cpp`, el único `sdl_poll_event` por el que pasa todo:

- `SDLK_AC_BACK` → `SDLK_ESCAPE`: en partida abre el menú de pausa
  (de ahí se sale), en menús/diálogos vuelve atrás.
- `SDL_APP_WILL/DIDENTERBACKGROUND` → `SDL_WINDOWEVENT_FOCUS_LOST`
  y `WILL/DIDENTERFOREGROUND` → `FOCUS_GAINED`: reutiliza el
  autopause de `level_runner` (activado por defecto en Android).
  SDL además bloquea el bucle de eventos y pausa el audio en
  segundo plano (`SDL_HINT_ANDROID_BLOCK_ON_PAUSE`, defecto on).
  Pega conocida: si el usuario había pausado a mano antes de
  salir, al volver se despausa (el autopause es un toggle).
- `SDL_APP_TERMINATING` → `SDL_QUIT`: salida limpia guardando
  preferencias/partida.
- `SDL_APP_LOWMEMORY` se deja pasar: nadie lo escucha hoy.

Riesgo que queda (del análisis): pérdida del contexto GL al pasar
a segundo plano en algunos fabricantes. El motor no tiene recarga
de texturas/FBO; SDL intenta preservar el contexto EGL. Solo se
sabe probando en hardware variado.

## 6. Exclusiones y bloque IPC

En `CMakeLists.txt` se excluyen del glob:

- `src/filesystem-android.cpp`: port antiguo con `AAssetManager`,
  no compila hoy y duplicaría `filesystem.cpp`. Los datos van
  extraídos a árbol real.
- `src/kre/FontSDL.cpp`: único usuario de SDL2_ttf; el motor usa
  el provider `freetype`.

**Boost.Interprocess** (`ANURA_NO_IPC=1`, opción
`FROGATTO_NO_IPC` ON por defecto): bionic no ofrece
`shm_open`/`sem_open`, así que en vez de esperar al fallo de
enlace se corta de raíz, manteniendo la API:

- `shared_memory_pipe.{hpp,cpp}`: sin Boost.Interprocess.
  `makeInMemoryPair()` funciona de verdad con colas en memoria
  (pasa su test unitario); los pipes con nombre entre procesos
  quedan inertes con aviso.
- `tbs_internal_server.cpp`: el servidor interno en el mismo
  proceso sigue compilando y funcionando; `spawn_server_on_localhost`
  devuelve 0 con error en log (no se puede lanzar otro proceso con
  semáforos con nombre). Frogatto no lo usa en partida normal.
- `tbs_web_server.{hpp,cpp}`, `tbs_server.cpp`: semáforos guardados
  tras el define; `termination_semaphore()` devuelve `void*`. Ojo:
  sí hay un llamante fuera, `tbs_server.cpp` (`heartbeat_internal`
  hacía `->try_wait()` sobre él); corregido al compilar, ver §9.

Con `FROGATTO_NO_IPC=OFF` se compila el código original, por si
algún día se quiere probar si bionic lo resuelve (no lo hará:
faltan los símbolos POSIX).

## 7. CMake: `native/CMakeLists.txt`

- `libmain.so` con el mismo glob de fuentes que el build de Linux
  (339 `.cpp` tras exclusiones) + ImGui vendorizado + shim +
  bootstrap. C++17, `-O3 -DNDEBUG` en Release, sin LTO,
  `-fno-strict-aliasing`, alineación de página 16 KB.
- Defines: `MOBILE_BUILD=1` (ojo: además de `TOUCH_SCREEN=true`
  pone la constante FFL `LOW_END_SYSTEM=1` y apaga el profiler por
  SIGPROF; es el define histórico móvil y parece lo correcto),
  `ANURA_GLES_VERSION`, `ANURA_NO_IPC`, `IMGUI_USER_CONFIG`,
  `IMGUI_DEFINE_MATH_OPERATORS`, `GLM_ENABLE_EXPERIMENTAL`.
- Dependencias de `../deps/prefix` (`include/` + `lib/`); si no
  existe pero sí `../deps/include`, usa `../deps`. Enlaza SDL2,
  SDL2_image, Boost filesystem/regex/system/thread/date_time/
  atomic, Cairo, pixman, FreeType, libpng, jpeg,
  vorbisfile/vorbis/ogg y zlib (estáticas en grupo por dependencias
  circulares, antes que las `.so` de SDL, ver §9), y de sistema
  `GLESv3`
  (o `GLESv2` con la opción), `EGL`, `log`, `android`, `dl`, `m`.
  La tarea pedía `GLESv2` en la lista; se enlaza GLESv3 por
  defecto siguiendo el análisis (ES3 primero: VAO/blit/NPOT core,
  los shaders ES 1.00 compilan igual) y GLESv2 queda a un
  `-DANURA_GLES_VERSION=2`.
- Si una dependencia aún no está en el prefijo, avisa y enlaza
  `-lXXX`: el configure no muere mientras `deps/` se construye.
- ImGui/GLM salen del árbol vendorizado de Anura
  (`buildsystem/linux-dynamic/build/src/`), apuntables con
  `-DIMGUI_DIR=` / `-DGLM_DIR=`.

## 8. Lo que falta / riesgos al compilar de verdad

1. **Boost en `deps/`**: hasta que esté, no hay chequeo de sintaxis
   completo ni enlace. Al llegar, lo primero que puede salir:
   asio/filesystem/regex sobre bionic y warnings convertidos en
   error por flags del toolchain (aquí no hay `-Werror`).
2. **Enlace**: orden de estáticas (cairo→pixman/freetype/png,
   vorbisfile→vorbis→ogg, boost_filesystem→system) y símbolos de
   SDL2_image según cómo se haya compilado (png/jpeg/webp).
3. **Primer arranque**: shaders de datos con alguna construcción
   que gl4es tapaba en la RG y GLES nativo no (precisión de
   varying, índices de array, `texture2D` en vertex…), FBO con
   formatos que algún driver rechace, NPOT en ES2 si se baja a 2.
4. **Ciclo de vida**: recrear la Activity en el mismo proceso con
   el estado global del motor sin reiniciar (`launchMode=
   singleInstance` y proceso que muere al salir, como dice el
   análisis), pérdida de contexto GL, autopause que despausa si
   ya estaba pausado a mano.
5. **Táctil**: `TOUCH_SCREEN` ya es true con `MOBILE_BUILD`; los
   controles táctiles del módulo van por eventos de ratón que SDL
   sintetiza. La capa de controles táctiles propia es otro frente.

## 9. Compilación completa y enlace (2026-12-19)

Con `deps/` listo (SDL2 2.32.10, Boost 1.88, Cairo 1.18.4…):

```sh
. toolchain/env.sh
cmake -S native -B native/build \
  -DCMAKE_TOOLCHAIN_FILE=$ANDROID_NDK_HOME/build/cmake/android.toolchain.cmake \
  -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-24 \
  -DANDROID_STL=c++_static -DCMAKE_BUILD_TYPE=Release
make -C native/build -k -j2
```

339 `.cpp` del motor + ImGui + shim + bootstrap. Primera pasada:
solo **6 errores en 5 ficheros** (y ~1.157 warnings, casi todos
`-Wreorder-ctor`/`-Wunused-private-field`/
`-Wunneeded-internal-declaration` del motor viejo; sin `-Werror`,
no bloquean). Corregidos en origen, sin tocar semántica:

| Fichero | Error | Arreglo |
|---|---|---|
| `src/asserts.cpp:121` | `ANDROID_LOG_INFO` sin declarar: se usaba `__android_log_print` sin incluir la cabecera | `#include <android/log.h>` tras `__ANDROID__`; de paso el mensaje va como `"%s"` y no como formato |
| `src/cairo.cpp:1065` | narrowing `double`→`float` en lista de inicialización (`extents.y_bearing`, único campo sin cast) | `static_cast<float>(...)` |
| `src/custom_object.cpp:1407` | narrowing `double`→`float` (`draw_scale_->as_float()` en el ternario de `BatchDrawItem`) | `static_cast<float>(...)` |
| `src/kre/SurfaceSDL.cpp:327` | narrowing `unsigned`→`int` en `SDL_Rect` | casts a `int` en ancho/alto |
| `src/tbs_server.cpp:292` | `termination_semaphore()->try_wait()` sobre el `void*` de `ANURA_NO_IPC` (el §6 decía que nadie lo llamaba; `heartbeat_internal` sí) | guarda `#if defined(ANURA_NO_IPC)`: solo `g_exit_server` |

Los tres narrowing son de clang/C++17 (en el build de escritorio
con GCC pasaban como warning); los casts reproducen la conversión
implícita que ya hacía el código.

**Enlace**: a la primera tras esos arreglos, pero con dos cosas que
corregir en `CMakeLists.txt`:

1. Faltaban `boost_thread`, `boost_date_time`, `boost_atomic` y la
   zlib estática de `deps/` (se enlazaba la `z` del sistema). Ahora
   van en el grupo de estáticas, como recomienda `deps/VERSIONS.md`.
2. **Trampa de orden**: con SDL2_image delante del grupo, los
   `png_*`/`deflate`/`inflate` de Cairo y del motor quedaban
   *indefinidos* en libmain y se resolvían en runtime contra
   SDL2_image, que exporta los png/z/jpeg que lleva dentro (495
   símbolos). Funcionaría (misma versión de libpng y el NEEDED la
   carga antes, con BIND_NOW), pero libmain quedaba atada a ese
   detalle: si SDL2_image se recompila con visibilidad oculta,
   libmain no carga. Arreglo: grupo de estáticas **antes** que
   SDL2/SDL2_image, más `-Wl,-Bsymbolic-functions` (las llamadas
   internas se atan a las copias propias, no a las de SDL2_image
   por interposición) y `-Wl,--exclude-libs,ALL` (no exportar los
   símbolos de las estáticas: 21.109 → 18.466 dynsyms definidos;
   los que quedan son del motor, SDL solo necesita `SDL_main`).

**Verificación del ELF** (`native/build/libmain.so`, y copia
`libmain-stripped.so` con `llvm-strip`):

- ELF64 AArch64, `SONAME libmain.so`, alineación LOAD `0x4000`
  (página 16 KB) en los 3 segmentos.
- NEEDED: `libSDL2_image.so`, `libSDL2.so`, `libGLESv3.so`,
  `libEGL.so`, `liblog.so`, `libandroid.so`, `libdl.so`,
  `libm.so`, `libc.so`. Sin `libc++_shared` (c++_static, como
  Boost) y sin `libz` (estática dentro).
- Exporta `SDL_main` (y `frogatto_set_game_dir` del bootstrap).
  586 símbolos indefinidos, todos SDL/IMG/GLES/EGL/bionic: ninguno
  de png/z/cairo/freetype/vorbis/boost.
- Tamaño: 354.227.288 B (338 MB, con debug_info) sin strip;
  **23.550.064 B (~22,5 MiB) stripped**, que es la que debe ir en
  el APK. SHA-256 stripped:
  `2ea062af0c61ada9562cf33b37aadeceb834a4fdb347b1c81720ec31351ec8b4`.

**Riesgos runtime que esto NO prueba** (nada ejecutado aún):

1. Primer arranque en hardware: shaders de datos contra GLES
   nativo, FBO/formatos en drivers reales, contexto ES3 (§8.3).
2. Ciclo de vida Android: pérdida de contexto GL al pasar a
   segundo plano, recrear la Activity con estado global sin
   reiniciar, autopause que despausa (§5, §8.4).
3. `-Bsymbolic-functions` + c++_static: la frontera con SDL es C
   pura, así que no debería haber RTTI/excepciones cruzando; si
   algo raro pasara al cargar, es el primer flag a retirar (el
   enlace sin él también funcionaba, ver arriba).
4. Rendimiento: `-O3` sin LTO y precision highp en fragment (§2);
   22,5 MiB de `.so` es normal para este motor, pero el tiempo de
   carga/relocalización en gama baja está por medir.
5. Datos: el árbol del juego tiene que estar extraído donde el
   bootstrap lo busca (§4) y `.frogatto4/` debe sobrevivir a las
   actualizaciones del APK.
