# Análisis Anura → Android APK (spike, sin compilar)

Fecha: 2026-12-19. Fuente: `~/workspace/portmaster-frogatto/source/anura`
(ya parcheada para PortMaster: perfil GL ES por env, shaders GLSL ES,
sin Boost.Locale) y datos de `~/workspace/portmaster-frogatto/package/frogatto`
(620 MB, ~7.000 ficheros). Referencias `fichero:línea` sobre esa fuente.

## Veredicto corto

Viable con trabajo moderado, sin reescribir el motor. Anura ya es
SDL2 + OpenGL 2.1 con shaders estilo GLSL ES 1.00 (auditados en el port
PortMaster: 82/83 compilan en GLES2) y quedan restos de un port Android
antiguo. Los tres frentes reales son: (1) sustituir GLEW/desktop GL por
GLES nativo con un shim, (2) cross-compilar dependencias que Android no
trae (Boost, Cairo, FreeType, Vorbis…), (3) empaquetar 620 MB de datos
que el motor solo sabe leer como árbol de ficheros real. Todo lo demás
(entry point, argumentos, guardados, audio, mando) encaja casi directo
en el `android-project` de SDL2.

## 1. Entry point y arranque

- `int main(int argcount, char* argvec[])` en `src/main.cpp:357`, sin
  `SDL_MAIN_HANDLED` en todo el árbol. `main.cpp` incluye
  `kre/SDLWrapper.hpp`, que incluye `<SDL2/SDL.h>` → `SDL_main.h`
  renombra `main` a `SDL_main` en Android automáticamente. Es decir:
  compilar los `.cpp` como `libmain.so` y dejar que `SDLActivity` lo
  llame funciona sin tocar el entry point.
- `argv[0]` se guarda en `g_anura_exe_name` y solo se usa para
  auto-update y para relanzarse como servidor TBS interno
  (`main.cpp:659-704, 847-859`; `tbs_internal_server.cpp:178`). Ambos
  desactivados por defecto; en Android `argv[0]` será `libmain.so` y
  no importa mientras no se activen.
- Ya existe bloque `__ANDROID__` en `main.cpp:395-399`:
  `freopen("stdout.txt"/"stderr.txt")` con rutas relativas. En Android
  el cwd del proceso es `/` (no escribible): ese bloque hay que
  sustituirlo por el `chdir` al directorio del juego (ver §3) o los
  logs se pierden en silencio.
- El log del motor va por `SDL_LogMessage` (`src/logger.cpp`), que en
  Android sale por logcat. Con `--log-file=engine.log` se redirige a
  fichero relativo al cwd (`main.cpp:327-342`); si no se puede abrir,
  `exit(-1)`. Útil para depurar en casa de amigos, igual que en RG.
- Al salir, `main` devuelve y `SDLActivity` termina. Ojo: el motor
  tiene mucho estado global/static (`loaded_paths()`, cachés de
  texturas/sonido) que no se reinicia si la Activity se recrea en el
  mismo proceso. Recomendación: `launchMode="singleInstance"` y que el
  proceso muera al salir del juego (comportamiento habitual de SDL2;
  verificar en el spike).

## 2. Cómo localiza datos y módulos: todo relativo al cwd

No hay búsqueda por ruta del ejecutable ni `SDL_GetBasePath`. Todo es
relativo al directorio de trabajo:

- `./master-config.cfg` si existe en el cwd: sus `arguments` se
  insertan al principio de argv (`main.cpp:457-478`). El del paquete
  PortMaster trae `--module=frogatto4 --log-file=engine.log
  --no-tests`.
- Módulos: `module::module_dirs()` = `modules/` (relativo al cwd),
  luego el dir DLC del usuario; en Android no hay dirs de sistema
  (`src/module.cpp:74-137`, `ANURA_SYSTEM_*` vacíos con `__ANDROID__`).
  `module::get()` busca `modules/<nombre>/module.cfg`
  (`module.cpp:373-395`) y `load()` monta base paths
  `modules/<nombre>/` + ruta de usuario, resolviendo dependencias
  (`frogatto4` depende de `gui`; en el paquete van también `icons` y
  `lib_2d`).
- Los argumentos de `module.cfg` se insertan en argv justo después de
  `--module=...` (`main.cpp:235-266`): para frogatto4 son
  `--force-strict-mode --set-fps=60 --vsync=1 --auto-size-window
  --virtual-window-width=800 --virtual-window-height=600
  --virtual-window-width-max=1066 …`. Lo que pase Java después en
  argv se parsea después y gana.
- El resto de datos core se lee con rutas relativas literales:
  `data/controls.cfg` (`main.cpp:540`), `data/gui.cfg`,
  `data/preload.cfg`, `data/tiles.cfg`, `data/shaders.cfg`, etc.
  `module::map_file()` prueba cada base path con `sys::file_exists`
  (`module.cpp:170-196`) y las enumeraciones recursivas
  (`get_unique_filenames_under_dir`) recorren `data/shaders/`,
  `data/fonts/`, `music/`, `sounds/`… (`main.cpp:1024-1060`,
  `sound.cpp:99-107, 2384`).

Conclusión: el motor exige un árbol real `data/ + images/ + modules/`
bajo el cwd. No sabe leer de un zip ni de assets de Android.

### El filesystem Android antiguo está muerto

`src/filesystem-android.cpp` (428 líneas) es el resto del port Android
histórico basado en `AAssetManager`: no compila hoy (incluye
`foreach.hpp`, que no existe; declara `get_files_in_dir` con un
parámetro `FILE_NAME_MODE` que ya no está en `filesystem.hpp`; llama a
un `GetJavaAssetManager()` que nadie define) y duplicaría símbolos con
`filesystem.cpp`. Como el CMake de Linux hace glob de `src/*.cpp`, en
Android ese fichero entraría y rompería la build: hay que excluirlo
explícitamente. Resucitar la vía assets exigiría además adaptar cada
consumidor que abre por ruta (`IMG_Load`, `TTF_OpenFont`, FreeType,
`ov_fopen`, Cairo PNG, `SDL_LoadWAV`, `ifstream`…): no compensa.

## 3. Guardados y preferences

- Con `__ANDROID__`, `set_preferences_path_from_module()` pone la ruta
  a `"." + nombre + "/"` (`src/preferences.cpp:579-580`), o sea
  `.frogatto4/` relativo al cwd. Ahí van `preferences.cfg`,
  `save.cfg`, `autosave.cfg` (+`.stat`) y todo lo que FFL escriba vía
  `user_data_path()` (slots, documentos, `editor_cache.cfg`…).
  `sys::write_file` crea directorios padre
  (`src/filesystem.cpp:157-168`), así que no hace falta pre-crearla.
- `--config-path=PATH` existe pero se parsea en el segundo bucle de
  argv, **después** de `load_preferences()` (`main.cpp:536` vs
  `preferences.cpp:1125`): la lectura inicial saldría de `.frogatto4/`
  y la escritura iría a otro sitio. No usarlo tal cual; o se deja el
  default relativo (simple, si el cwd es escribible) o se parchea
  `set_preferences_path_from_module` para usar
  `SDL_GetPrefPath()`/`SDL_AndroidGetExternalStoragePath()`.
- `save_preferences()` solo se llama al salir limpio
  (`main.cpp:1216`); el guardado de partida (`save.cfg`) lo escribe el
  juego al jugar (`level_runner.cpp:1540`,
  `custom_object_functions.cpp:860`). Matar la app no pierde partida,
  pero sí cambios de opciones/resolución no volcados.
- Defaults Android heredados que hay que corregir por argv o parche
  (`preferences.cpp:451-468`):
  - `load_compiled_ = true`, pero el paquete no trae
    `data/compiled/gui.cfg` → `main.cpp:1098` fallaría al parsear y
    saldría. Imprescindible `--no-compiled` (o parchear el default).
  - `use_16bpp_textures_ = true` y el chequeo de memoria que lo
    revertiría (`set_32bpp_textures_if_kb_memory_at_least`) no hace
    nada en Android porque `sys::get_available_memory()` devuelve
    `false` fuera de iOS (`src/sys.cpp:66-70`). Pasar `--textures32`.
  - `send_stats_ = false`, `use_joystick_ = true`: correctos.
- Idioma: `i18n::use_system_locale()` lee `LANG`/`LC_ALL`
  (`src/i18n.cpp:469-474`), que en Android no están → inglés. Arreglo
  fácil: Java hace `Os.setenv("LANG", "es_ES.UTF-8", true)` (o el
  locale del sistema) antes de arrancar el hilo nativo, o parche a
  `SDL_GetPreferredLocales()`.

## 4. Filesystem y Boost

- `sys::` (`src/filesystem.cpp`, 601 líneas) es la capa de ficheros:
  Boost.Filesystem para iterar directorios, `exists`, `rename`,
  permisos, `current_path`; `ifstream/ofstream` para leer/escribir.
  En Android/bionic todo eso funciona sobre un árbol extraído en
  almacenamiento interno/externo de la app. `inotify` para hot-reload
  del editor (`filesystem.cpp:339-389`, solo con `__linux__`, que
  Android define): compila en bionic y solo se activa con el editor
  (`FilesystemManager` ni se instancia con `NO_EDITOR`,
  `main.cpp:869-871`).
- Boost usado: compilado → filesystem, regex, system (y atomic como
  dependencia, como en el paquete PortMaster). Header-only →
  algorithm, lexical_cast, property_tree, random, asio, interprocess,
  tokenizer, uuid, etc. Boost.Locale ya está eliminado por el parche
  PortMaster (arrastraba ICU); Boost.Regex hay que compilarlo sin ICU
  igual que allí.
- Riesgo Boost: `boost::interprocess` (`shared_memory_pipe.cpp`,
  `tbs_internal_server.cpp`, `tbs_server.cpp`, `tbs_web_server.cpp`)
  usa `shm_open`/`sem_open` y `/dev/shm`, que bionic no ofrece como en
  glibc. Es código de servidor multiplayer/IPC que Frogatto no usa en
  partida normal, pero está compilado y referenciado desde `main`
  (`SharedMemoryPipeManager`, `internal_server_manager` con
  `internal_tbs_server_=false` por defecto). Plan: comprobar en el
  primer enlace si bionic lo resuelve; si no, stub/excluir ese bloque
  (servidor interno + shared memory pipe) tras un `#ifdef __ANDROID__`
  con implementaciones vacías. `boost::asio` (http_client, stats,
  multiplayer) sí debería compilar sobre sockets bionic; sin uso en
  arranque si no hay auto-update ni stats.

## 5. Gráficos: GLEW/desktop GL → GLES

Estado actual: único backend registrado es `DisplayDeviceOpenGL`
(`kre/DisplayDeviceOGL.cpp:50`); el enum `DISPLAY_DEVICE_OPENGLES`
existe pero no hay clase detrás. La ventana pide por defecto contexto
desktop OpenGL 2.1 compatibility, depth 24/stencil 8
(`kre/WindowManager.cpp:76-82, 155-210`), con el parche PortMaster
`FROGATTO_GL_PROFILE=es` para pedir ES 2.0. En Android no hay GL de
escritorio: hay que pedir perfil ES siempre (parche: default ES con
`__ANDROID__`, sin depender de env).

### Ruta recomendada: GLES nativo + shim de GLEW

No hace falta gl4es en Android (ver abajo). El uso de GL del motor es
casi todo ES2-compatible (shaders programables, VBO, FBO, texturas);
los shaders ya están auditados a GLSL ES 1.00 para PortMaster. Trabajo
concreto:

1. **Shim `GL/glew.h`** propio en el include path (14 ficheros lo
   incluyen): incluye `<GLES2/gl2.h>` (+`gl2ext.h`, o GLES3, ver
   punto 4), define los símbolos GLEW que se usan con el valor
   correcto en ES — `GLEW_ARB_framebuffer_object=1` (si es 0, FBO cae
   a la rama EXT muerta, `kre/FboOGL.cpp:111,246`),
   `GLEW_EXT_blend_minmax=1` con `GL_MIN_EXT/GL_MAX_EXT` → `GL_MIN/
   GL_MAX`, `GLEW_ARB_explicit_attrib_location=0` (evita el shader
   GL 3.2 de fuentes, `kre/ShadersOGL.cpp:753`),
   `GLEW_EXT_framebuffer_multisample/packed_depth_stencil` según
   contexto — y stubs `glewInit()=GLEW_OK`, `glewIsSupported()=0`,
   `glewGetErrorString()`. Ojo: el shim **no** debe definir
   `GL_ARB_vertex_array_object`, porque el backend ImGui lo usa como
   guarda para VAO (`kre/imgui_impl_sdl_gl3.cpp:104,329`).
2. **Enums y funciones desktop que no existen en ES2**: definir en el
   shim los enums que solo aparecen en `switch` de conversión
   (`GL_DOUBLE`, `GL_FIXED`, `GL_TEXTURE_1D/3D`, `GL_GEOMETRY_SHADER`,
   `GL_POINT_SPRITE`, `GL_NUM_EXTENSIONS`…) y dar stubs no-op con log
   a las funciones de caminos muertos o de editor: fixed-function
   (`glPushMatrix/glTranslatef/glVertexPointer/glColor4ub/
   glLineStipple`, en `draw_scene.cpp:572-595`, `normal_map.cpp`,
   `voxel_*`, `widget_editor.cpp`), `glTexImage1D/3D` y
   `glTexSubImage1D/3D` (`kre/TextureOGL.cpp:650-667`, solo si se
   piden texturas 1D/3D), `glVertexAttribI*`, `glMapBuffer`,
   `glMultiDrawArrays`, instancing. Auditar cada stub: si un camino
   vivo lo llama, hay que implementarlo de verdad, no taparlo.
3. **Transformación de shaders al compilar** (`Shader::compile`,
   `kre/ShadersOGL.cpp:848-865`, único punto por el que pasan los 26
   builtin + los de `data/shaders.cfg` y módulo, 19 con `#version`):
   - `#version 120/150` → `#version 100` (ES rechaza 120).
   - Inyectar `precision mediump float;` en fragment shaders: hoy
     ninguno declara precision (en desktop no hacía falta; en ES el
     fragment no tiene default y no compila).
   - Quitar el sufijo `f` de literales float (quedan 2, p. ej.
     `0.0f` en `circle_fs`, `ShadersOGL.cpp:161`).
   - El fallback que auto-añade `#version 120..150` a shaders sin
     versión debe añadir `#version 100` en Android.
   - Igual para los dos shaders del backend ImGui
     (`imgui_impl_sdl_gl3.cpp:277-303`, sin versión ni precision).
   Los shaders ya no usan `gl_FragData` (alphaizer parcheado en
   PortMaster) ni arrays dinámicos problemáticos (blur parcheado).
4. **ES2 vs ES3**: pedir contexto ES 3.0 simplifica (VAO,
   `glBlitFramebuffer`, renderbuffer multisample, `glGetStringi`,
   `GL_NUM_EXTENSIONS` existen; los shaders ES 1.00 compilan igual en
   contexto ES3) y prácticamente todo móvil con minSdk 24 lo soporta.
   A cambio hay que enlazar `-lGLESv3` y un móvil solo-ES2 no
   arrancaría. Para el spike: ES3 primero; si se quiere cubrir ES2,
   stubs para esas funciones y MSAA desactivado (el motor solo usa
   multisample si se pide `--msaa`, `main.cpp:922-924`).
   En `DisplayDeviceOGL::init` las comprobaciones de extensiones usan
   nombres desktop (`GL_EXT_framebuffer_object`,
   `GL_ARB_texture_non_power_of_two`, `DisplayDeviceOGL.cpp:183-186`):
   en ES darán `false` (NPOT con wrap/mipmap limitado en ES2; en ES3
   es core). Parchear esos flags a `true` en Android/ES3 y no llamar
   `glEnable(GL_POINT_SPRITE)` (`:209`, inválido en ES; el tamaño de
   punto ya va por shader).
5. **Pérdida de contexto GL** al pasar a segundo plano: el motor no
   tiene recarga de texturas/FBO. SDL2 en Android intenta preservar el
   contexto EGL al pausar, pero no está garantizado en todos los
   fabricantes. Riesgo a probar en hardware real; mitigación cara si
   aparece (recrear recursos al volver). Relacionado: no hay manejo
   de `SDL_APP_*`; el autopause por pérdida de foco existe
   (`level_runner.cpp:1469-1486`) pero `allow_autopause_` es `false`
   por defecto → pasar `--autopause`.

### Ruta descartada: gl4es en Android

En la RG gl4es traduce sobre el contexto ES que crea SDL con su
wrapper EGL y modos `LIBGL_FB` de fbdev/GBM. En Android, SDL crea el
contexto EGL/GLES por su cuenta (dlopen de las libs del sistema), sin
pasar por el wrapper de gl4es, y no hay modo `LIBGL_FB` para Surface
de Android. Interponerlo sería un proyecto en sí mismo, y encima
innecesario: los shaders ya son GLSL ES. Nativo es más limpio.

## 6. SDL2: ventana, audio, mando, táctil

- **Ventana**: `SDL_Init(SDL_INIT_VIDEO)` vía `SDL::SDL`
  (`kre/SDLWrapper.hpp:49-62`), `SDL_CreateWindow` con
  `SDL_WINDOW_OPENGL | SDL_WINDOW_ALLOW_HIGHDPI` y
  `SDL_WINDOW_FULLSCREEN_DESKTOP` si fullscreen
  (`WindowManager.cpp:210, 262-290`), swap con `SDL_GL_SwapWindow`,
  vsync con `SDL_GL_SetSwapInterval(-1)` y fallback a 1
  (`main.cpp:1010-1016`; en Android el swap interval lo manda el
  compositor, inofensivo).
- **Resolución**: no pasar `--width/--height` (eso es para la RG
  640×480). Con `--fullscreen` + `--auto-size-window` (ya viene en
  module.cfg) el motor toma el tamaño del display
  (`screen_handling.cpp:143-150`), ajusta el ancho virtual 800→hasta
  1066 para casar aspecto con virtual 800×600
  (`preferences.cpp:756-765`) y renderiza a pantalla completa. En un
  móvil 20:9 el tope 1066 (16:9) deja estiramiento horizontal leve;
  se puede subir con `--virtual-window-width-max=1400` en argv (se
  parsea tras los args del módulo y gana) a costa de ver más escenario
  del previsto. La resolución elegida se guarda en preferences.cfg al
  salir limpio y se reusa; bloquear orientación a landscape en el
  manifest.
- **Audio: no usa SDL_mixer.** `sound.cpp:31` incluye
  `<SDL2/SDL_mixer.h>` pero no hay ni una llamada `Mix_` en el árbol.
  El mezclador es propio: `SDL_OpenAudioDevice` 44,1 kHz float estéreo
  con callback (`sound.cpp:1905-1917`), música Ogg Vorbis decodificada
  en hilo propio con libvorbisfile directo (`ov_fopen/ov_read`,
  `sound.cpp:176-185, 231-323`), efectos WAV vía `SDL_LoadWAV` u Ogg
  (`sound.cpp:728-804`). Dependencias reales: SDL2 audio + ogg/vorbis.
  SDL_mixer se puede eliminar quitando el include.
- **Imagen/fuentes SDL**: SDL2_image sí se usa (`IMG_Load`,
  `IMG_SavePNG`; PNG y algún TGA). SDL2_ttf solo lo usa
  `kre/FontSDL.cpp`, registrado como provider "SDL" pero el motor
  selecciona "freetype" (`main.cpp:1058`): excluyendo `FontSDL.cpp`
  se cae la dependencia SDL_ttf entera.
- **Mando**: `joystick::Manager` inicializa JOYSTICK +
  GAMECONTROLLER + HAPTIC, abre game controllers con mapping SDL y
  joysticks crudos, y escucha `CONTROLLERDEVICEADDED/REMOVED`
  (`src/joystick.cpp:65-180`). En Android eso cubre mandos Bluetooth/
  USB vía SDL. Resto histórico: con `__ANDROID__` solo abre el
  joystick 0 al arrancar (`joystick.cpp:76-80`); los que se conecten
  después entran por el evento. Quitar ese `#if` para abrir todos.
  El rumble de bienvenida (`start_rumble`, 1 s) en móvil puede vibrar
  el teléfono si SDL lo expone como haptic: valorar
  `--start-rumble=false`.
- **Táctil**: no hay manejo `SDL_FINGER*` en el motor; los controles
  táctiles son del módulo (`touch_controls.cfg`,
  `iphone_controls.cfg`) y funcionan con eventos de ratón, que SDL en
  Android sintetiza desde el toque por defecto. Pero la constante FFL
  `TOUCH_SCREEN` solo es `true` con `MOBILE_BUILD`
  (`src/formula_constants.cpp:62-66`), que además activa
  `LOW_END_SYSTEM` y desactiva el profiler por SIGPROF. Definir
  `MOBILE_BUILD` en la build Android parece lo correcto (es el define
  histórico de iOS/Android); verificar que ningún otro sitio lo use
  para algo iOS-específico (`speech_dialog.cpp`, `unit_test.hpp`).

## 7. ImGui, Cairo, FreeType, Vorbis

- **ImGui** 1.89.7 vendorizado por FetchContent en el CMake de Linux
  (descarga de red en configure; para Android mejor fijarlo en el repo
  o en el árbol del proyecto). Uso real: backend propio antiguo
  `kre/imgui_impl_sdl_gl3.cpp` + `theme_imgui.cpp` +
  `imgui_additions/` + UI de partículas. Se inicializa siempre
  (`WindowManager.cpp:292`, `main.cpp:1155`) aunque en partida apenas
  se dibuje; no se puede quitar sin tocar WindowManager. Con el shim
  GLES y precision en sus shaders debería funcionar; es código
  ES-friendly (attribute/varying, sin VAO si no se define la macro).
- **Cairo**: uso intenso pero acotado a superficies de imagen:
  `cairo_image_surface_create(_from_png)`, `cairo_create`,
  `cairo_ft_font_face_create_for_ft_face` (24 ficheros, ~650 llamadas;
  `src/cairo.cpp`, `kre/VGraphCairo.cpp`, `svg/`, `xhtml/`). Nada de
  Xlib/PDF/PS. Build mínima: image + png + ft, sin fontconfig ni X11
  (en PortMaster hubo que empaquetar la cadena X11 de Ubuntu; aquí se
  compila a medida y desaparece). Necesita pixman + libpng + FreeType.
- **FreeType**: provider de fuentes principal (`kre/FontFreetype.cpp`)
  y caras para Cairo. Cross-compilar sin harfbuzz/brotli si se puede
  (las fuentes del juego son TTF/OTF locales en `data/fonts*`).
- **Vorbis/Ogg**: libvorbisfile + libvorbis + libogg, sin más.
- **zlib**: la trae el NDK (`-lz`). **libpng**: para Cairo/SDL_image.
- **GLM**: header-only, vendorizado igual que ImGui.

Estrategia de dependencias: estáticas dentro de `libmain.so` siempre
que se pueda (Boost filesystem/regex/system, Cairo, pixman, FreeType,
png, ogg, vorbis) para no pelear con orden de carga de `.so` en
`SDLActivity.getLibraries()`. SDL2 y SDL2_image como `.so` del
proyecto SDL (es lo que espera su plantilla). Vías de cross-compile a
probar en el spike, en orden: vcpkg con triplet `arm64-android`,
conan con profile Android, o builds manuales con el toolchain del NDK
(cairo/pixman son meson; boost es b2 con clang del NDK). Esto, junto
con el shim GLES, es el grueso del trabajo.

## 8. Hilos, señales y POSIX vs bionic

- **Hilos**: la abstracción `threading::` usa SDL
  (`SDL_CreateThread/Mutex/Cond`, `src/thread.cpp`), más
  `std::thread` puntual (`formula.cpp:5955`) y `std::async`
  (cairo, superficies, svg, url_handler). Hilos vivos en partida:
  loader y mezclador de sonido, carga de niveles en segundo plano
  (`load_level.cpp:115,211`), pool de tareas
  (`background_task_pool.cpp`), reconstrucción de tiles
  (`level.cpp:1147`). Todo eso es portable a bionic con libc++ del
  NDK; el GC de FFL ya contempla hilos worker
  (`THREAD_ALLOCATES_COLLECTIBLE_OBJECTS`). Sin pthread directo.
- **Señales**: casi nada. `raise(SIGABRT)` en asserts
  (`asserts.cpp:138-145`, con `__android_log_print` ya previsto) y el
  profiler con `signal(SIGPROF)` + `setitimer(ITIMER_PROF)`
  (`formula_profiler.cpp:1300-1306`), desactivado con `MOBILE_BUILD`
  y solo activo si se pide `--profile`. Sin `sigaction`.
- **fork/exec/system/popen**: solo en caminos que no se ejecutan en
  partida: auto-update (`auto_update_window.cpp`, `main.cpp:698,855`),
  servidor TBS interno y de matchmaking (`tbs_internal_server.cpp:165`,
  `tbs_matchmaking_server.cpp`), editor de texto externo
  (`external_text_editor.cpp`, popen) y dos `system()` tras funciones
  FFL de depuración (`custom_object_functions.cpp:321,368`). Compilan
  en bionic (fork/execv/system/popen existen) aunque en Android no
  tengan sentido; el problema no es compilarlos, es que nadie los
  invoque. `waitpid` incluido vía `<sys/wait.h>` en `main.cpp:33`:
  existe en bionic.
- **Lo que bionic no tiene / distinto**:
  - `shm_open`/`sem_open`/`/dev/shm` para Boost.Interprocess (ver §4):
    principal sospechoso de fallo de enlace.
  - `execinfo.h`/`backtrace`: ya guardado tras `__GLIBC__`
    (`asserts.cpp:31-36`); en Android `output_backtrace` queda vacío.
  - `malloc.h`/`mallinfo`: `sys.cpp` lo guarda tras `__GLIBC__`; en
    Android devuelve stubs. Bien.
  - Clipboard: la condición de `clipboard.cpp:28` es cierta en Android
    por `__linux__` y usa SDL; el `init_clipboard` excluye Android
    explícitamente. Bien.
  - `getenv("HOME")` en `expand_path` (`preferences.cpp:630`): solo se
    llega si una ruta empieza por `~`, y la ruta Android es `.frogatto4/`
    sin `~`. Si HOME no existe y algo lo dispara, `std::string(nullptr)`
    revienta: parche defensivo barato.
  - Sockets/asio: bionic OK. Sin permiso INTERNET no habrá red; el
    juego no la necesita (stats y auto-update off por defecto).
- **Editor y servidores compilados**: el glob mete 341 `.cpp`
  (editor, voxel, tbs_*, http_server, utilidades). Como en PortMaster,
  compilar todo es lo seguro para enlazar; el binario aarch64
  despojado era 17 MB, `libmain.so` similar. `NO_EDITOR` recortaría
  bastante (y el inotify), pero es una configuración no probada en
  este árbol: probarla como optimización posterior, no como base.

## 9. Estrategia concreta propuesta

### Proyecto

- Partir del `android-project` de SDL2 (2.28+; no SDL3) con Gradle +
  CMake (`externalNativeBuild`), NDK reciente (alineación 16 KB para
  Android 15+), `arm64-v8a` primero. `armeabi-v7a` después solo si
  hace falta: upstream declara builds 64-bit y Play exige 64-bit.
  minSdk 24 razonable para amigos; targetSdk el que pida la plantilla.
- `libmain.so` = glob de `src/*.cpp src/hex src/kre src/svg src/tiled
  src/treetree src/xhtml src/imgui_additions` + ImGui vendorizado,
  **excluyendo** `src/filesystem-android.cpp` y `src/kre/FontSDL.cpp`,
  con defines `MOBILE_BUILD`, `IMGUI_USER_CONFIG=…/imconfig_anura.h`,
  `IMGUI_DEFINE_MATH_OPERATORS`, `GLM_ENABLE_EXPERIMENTAL`, C++17,
  `-O3 -DNDEBUG` sin LTO al principio (el Release de Anura mete LTO
  con flags frágiles; en PortMaster ya se evitó).
- Dependencias estáticas en `libmain.so`: Boost
  filesystem/regex/system, Cairo (image+png+ft) + pixman, FreeType,
  libpng, ogg/vorbis/vorbisfile. Dinámicas: `libSDL2.so`,
  `libSDL2_image.so` (PNG; sin jpeg/webp/tiff si no se usan),
  sistema: `libGLESv3` (o v2), `libEGL` vía SDL, `liblog`, `libz`,
  `libandroid`, `libdl`, `libm`.
- Shim GLES en `compat/GL/glew.h` + `compat/gles_shim.cpp` (stubs con
  log), transformación de shaders en `Shader::compile`, default ES en
  `WindowManager` con `__ANDROID__`, flags de capacidades ES en
  `DisplayDeviceOGL::init`, fuera `GL_POINT_SPRITE`.
- Parche de arranque en `main.cpp` (`__ANDROID__`): `chdir` a
  `<externalFilesDir>/game` vía `SDL_AndroidGetExternalStoragePath()`
  (fallback a internal), sin freopen a stdout.txt; log a logcat y a
  `engine.log` si se pasa `--log-file`.

### Datos: extracción en primer arranque (no assets directos)

- Empaquetar el árbol (`data/`, `images/`, `modules/`; sin binarios
  aarch64, sin gl4es, sin cover/screenshot, sin `master-config.cfg`)
  como un único `assets/game.zip`. Un solo fichero evita listar
  ~7.000 assets con `AAssetManager` y permite deflate: música Ogg
  (322 MB) y PNG apenas comprimen, pero WAV (155 MB), SVG (2.623
  ficheros) y cfg sí; el tamaño final del APK hay que medirlo, no
  estimarlo. Marcar el zip como `noCompress` para no comprimir dos
  veces.
- Activity lanzadora propia (antes de `SDLActivity`): si falta el
  sello de versión (`game/.data-version` ≠ versionCode/hash del zip),
  extrae con barra de progreso a `getExternalFilesDir(null)/game`
  (visible para rescatar logs/guardados sin root, sin permisos;
  fallback a `filesDir` si no hay externo), preservando
  `game/.frogatto4/` en actualizaciones. Después lanza la
  `GameActivity extends SDLActivity`.
  - Coste: ~620 MB extraídos + el APK: >1,2 GB instalados. Es el
    precio de que el motor lea por rutas. Alternativas futuras si
    duele: transcodificar WAV→Ogg (el loader acepta ogg en efectos),
    podar `modules/icons` (13 MB) y locales no usados, o servir datos
    desde el zip con un VFS propio (proyecto aparte).
  - Extracción interrumpida: extraer a `game.tmp/` y renombrar, o
    sello solo al final y re-extraer si no cuadra.
- `GameActivity.getLibraries()` = `{"SDL2", "SDL2_image", "main"}` y
  `getArguments()` equivalente al launcher de PortMaster pero para
  móvil:

  ```
  --module=frogatto4
  --fullscreen
  --no-tests
  --no-compiled
  --textures32
  --autopause
  --log-file=engine.log
  --virtual-window-width-max=1400   (opcional, según gusto)
  ```

  Sin `--width/--height`: la resolución la pone el display (§6).
  Sin master-config en el árbol extraído para no duplicar
  `--module` (cargaría el módulo dos veces). Java pone además
  `LANG` según el locale del sistema antes de arrancar.
- Manifest: landscape, `configChanges` como pide SDL, sin permiso
  INTERNET (no hace falta), icono desde el cover del port.

### Orden de spike sugerido

1. Proyecto SDL2 vacío + `libmain.so` con un main que loguee: valida
   Gradle/NDK/ABI y el ciclo de vida.
2. Cross-compilar dependencias estáticas (Boost, Cairo/pixman,
   FreeType, png, ogg/vorbis) y enlazar Anura completo con el shim
   GLES: aquí saldrán los fallos bionic (interprocess) y de símbolos
   GL. Iterar stubs hasta que enlace.
3. Extracción de datos + chdir + argumentos: primer arranque hasta el
   título. Aquí saldrán shaders (precision/version) y FBO.
4. Partida real: audio, mando Bluetooth, táctil, pausa/reanudar,
   rotación bloqueada, guardar/cargar, salir y reentrar.
5. Pulido: tamaño APK, icono, nombre, `NO_EDITOR` si compensa,
   armeabi-v7a solo si alguien lo necesita.

## 10. Riesgos ordenados

1. **Shim GLES y caminos GL no auditados** — stubs que tapen llamadas
   vivas (FBO multisample, texturas NPOT en ES2, blend min/max,
   puntos) darían fallos visuales silenciosos. Mitigación: stubs con
   log ruidoso y ES3 como base.
2. **Cross-compile de dependencias** — Cairo/pixman (meson) y Boost
   (b2) con NDK son la parte más tediosa; vcpkg/conan pueden ahorrarla
   o pueden pelear con versiones. Sin compilar no se puede cerrar.
3. **Boost.Interprocess en bionic** — probable fallo de enlace por
   `shm_open`/`sem_open`; requiere stub del bloque servidor/IPC.
4. **Tamaño e instalación** — APK de cientos de MB y >1,2 GB tras
   extraer; extracción lenta en móviles modestos y espacio justo.
   Compartir por Telegram como los ports RG será pesado.
5. **Pérdida de contexto GL / ciclo de vida** — sin recarga de
   recursos; depende del fabricante. Solo se sabe probando en
   hardware variado.
6. **Defaults Android heredados** — `load_compiled` y 16bpp rompen o
   degradan el arranque si se olvidan `--no-compiled --textures32`;
   `TOUCH_SCREEN` exige `MOBILE_BUILD`; idioma exige `LANG`.
7. **Estado global al recrear la Activity** — relanzar en el mismo
   proceso puede heredar cachés del motor; forzar proceso nuevo.
8. **Rendimiento** — en la RG va a 37-50 FPS a 640×480 con gl4es; un
   móvil moderno a 1080p+ con GLES nativo debería ir sobrado, pero el
   virtual 1066×600 y los shaders de blur/agua a resolución completa
   hay que medirlos en un gama baja.
