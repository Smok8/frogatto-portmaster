# Frogatto & Friends v2.1 para PortMaster

Plataformas de acción-aventura 2D con pixel art cuidado: Frogatto, una
rana que se gana la vida como aventurero, explora bosques, cuevas y
ciudades. Juego completo (módulo 5.1 sobre el motor Anura), en español,
a pantalla completa 640×480.

## Instalación

1. Copia `frogatto-v2.1.zip` a la carpeta `autoinstall` de PortMaster:
   - Knulli: `/userdata/roms/ports/autoinstall`
   - ROCKNIX: `/roms/ports/autoinstall`
2. Abre PortMaster para que lo instale.
3. Lanza **Frogatto & Friends** desde Ports.

No necesita archivos extra: el juego va completo dentro del zip
(por eso pesa lo que pesa: lleva toda la música y los sonidos).

## Controles

- Cruceta o stick izquierdo: moverse (arriba para hablar/abrir puertas,
  abajo para agacharse).
- **A**: saltar / confirmar en menús.
- **B**: lengua (interactuar, agarrar) / cancelar.
- **Y**: ataque.
- **X**: correr.
- **Start**: menú / pausa.
- **Select + Start**: salir del port.

Si tu mando lleva etiquetas tipo Xbox y los botones te quedan
cruzados, crea el archivo vacío `frogatto/conf/no-swap-buttons`
para desactivar el intercambio A<->B / X<->Y de la v1.8.

En la pantalla de título caminas hasta la puerta de "Nuevo juego" o
"Cargar juego" y pulsas arriba para entrar.

## Guardados

Partidas y preferencias quedan dentro del port, en
`frogatto/conf/.frogatto4/`.

## Licencia (importante si lo compartes)

- Motor Anura: zlib.
- Juego Frogatto & Friends: CC BY 3.0 en general, pero niveles,
  personajes, tiles, sonidos y música son **CC BY-NC-SA 4.0**.
- Es decir: se puede compartir **sin uso comercial**, con atribución
  a sus autores y manteniendo la misma licencia. No lo vendas ni lo
  uses comercialmente. Textos completos en `frogatto/licenses/`.

## Estado v2.1

- La v2.1 empaqueta `libstdc++.so.6` y `libgcc_s.so.1` propias:
  en un Knulli más viejo (RG35XX H Plus) el juego ni arrancaba,
  `GLIBCXX_3.4.32 not found` en la libstdc++ del sistema. El
  shim de glibc además cubre `__isoc23_strtoll/wcstol`,
  `arc4random(_buf)`, `hypot` y `_dl_find_object` para firmwares
  con glibc anterior a 2.38.

- La v1 no arrancó en RG40XX H con Knulli Firefly (segfault sin
  salida): el launcher metía la carpeta de gl4es en
  `LD_LIBRARY_PATH` y gl4es se cargaba a sí mismo como EGL real.
  La v1.1 lo corrige (RUNPATH `$ORIGIN`, EGL/GLES del firmware por
  ruta absoluta) y respeta el modo framebuffer que pide cada
  firmware: en H700/Knulli es fbdev/Mali (`LIBGL_FB=2`), sin
  DRM/KMS; GBM solo se intenta si existe `/dev/dri/card0`.
- Verificado en x86_64 a 640×480: título y partida en español con
  mando simulado, captura real.
- Binario aarch64 verificado bajo QEMU (carga, gl4es y menú).
  QEMU no prueba el driver Mali fbdev de la consola real.
- **Sin probar todavía en RG real la v1.1**: arranque con gl4es en
  Knulli/ROCKNIX, rendimiento y audio en consola. Si falla, manda
  el `log.txt` completo de `ports/frogatto/` y tu firmware; el
  log ahora incluye diagnóstico gráfico (dispositivos, librerías
  EGL/GLES del sistema y cada intento de arranque).

- La v1.2 ya arrancaba el motor en la RG pero moría creando la
  ventana OpenGL: Anura pedía contexto desktop 2.1 y el Mali fbdev
  solo crea contextos GLES. La v1.3 pide contexto GLES 2.0
  (gl4es traduce las llamadas desktop), registra cada paso de
  ventana/contexto/GLEW en el log e incluye un mini test GL
  (`gltest`) antes de cada intento. Sin probar todavía en RG real.

- La v1.3 ya creaba ventana y contexto en la RG (Mali-G31, primer
  swap OK) pero moría compilando el shader `blur7_fs`: GLSL ES no
  acepta `vec2 * int`. La v1.4 corrige ese patrón en los tres
  generadores de blur del motor y en los shaders de datos auditados,
  y prueba primero la combinación que creó contexto (ES2 + wrapper
  EGL de gl4es). Sin probar todavía en RG real.

- La v1.4 pasaba blur7 en la RG pero moría en el siguiente shader,
  `alphaizer_fs`: escribía `gl_FragData[1]` (MRT) y el Mali-G31
  GLES2 solo tiene un draw buffer (`S0020: Array subscript too
  big`). La v1.5 lo deja en una sola salida `gl_FragColor` (su
  único uso era código comentado de drop-shadow) y audita los 59
  shaders del motor y del módulo compilándolos como GLSL ES 1.00
  en Mesa: corregidos también los constructores de array y
  aritmética int/float de los shaders de líquidos, el `1-fb_color`
  de shadow y las globales no constantes de marching_ants.
  Sin probar todavía en RG real.

- La v1.5 pasaba alphaizer en la RG pero moría en
  `background_blur_hor_fs`: inicializador de array
  `float gaussian[9] = float[](...)` e indexado dinámico, inválidos
  en GLSL ES 1.00 (`L0001: Expected ';', found '='`). La auditoría
  de la v1.5 no lo cazó porque su extractor solo leía los dos
  `data/shaders.cfg` y este shader vive en
  `modules/gui/data/shaders/blur.cfg`. La v1.6 desenrolla el blur
  horizontal y vertical con pesos constantes, y el extractor ahora
  escanea todos los cfg/gl del paquete (83 shaders) con chequeos
  estrictos ES además de compilar en Mesa GLES2: 82/83 OK (el fallo
  es `font_shader_vs_layout`, que no se usa en este stack).
  Corregidos de paso los shaders que Mesa rechazaba y el Mali
  habría rechazado al cargarlos: whitewater, ant_highlight
  (inicializadores de uniform), tree_seaside3, el ejemplo distort
  y los `.gl` heredados; y el indexado dinámico de arrays uniform
  en los líquidos pasa a ternarias con índices constantes.
  Sin probar todavía en RG real.

- La v1.6 en la RG avanzó mucho (vibró, pantalla negra, amago de
  música, cargó shaders/texturas/HUD) pero se salió con segfault
  tras `gui/hud4.png`. Esa vez el entorno gráfico era el malo:
  `libgl_knulli.txt` no encontró `glxinfo` y cayó a `LIBGL_FB=4`
  (GBM), y un nodo `/dev/dri/card0` aparecido esa mañana hizo que
  el launcher ya no pusiera `SDL_VIDEODRIVER=mali`; gl4es GBM
  quedó deshabilitado y el renderer fue "unknown". En los
  intentos anteriores `LIBGL_FB=2` + `SDL_VIDEODRIVER=mali` sí
  creó contexto Mali-G31 real. La v1.7 fuerza ese entorno bueno
  en Knulli siempre (FB=2, mali, ES2 + wrapper gl4es primero),
  sin depender de la detección de libgl ni de `/dev/dri`; ROCKNIX
  mantiene su modo kmsdrm. El log añade duración del intento y
  últimos recursos cargados. Sin probar todavía en RG real.

- **La v1.7 funciona en RG real** (RG40XX H, Knulli, 2026-12-19):
  primer arranque confirmado por Smok. Único pero: la B saltaba
  y la A era la lengua, porque el mapping que exporta PortMaster
  es posicional tipo Xbox y las etiquetas de la RG son Nintendo.
  La v1.8 intercambia A<->B y X<->Y en el mapping SDL del
  launcher (como Knytt Classic v1.7), así la A salta/confirma,
  la B lengua/cancela, la Y ataca y la X corre, como dicen los
  controles de arriba. Si tu mando es tipo Xbox o te gustaba
  cruzado, crea el archivo vacío `frogatto/conf/no-swap-buttons`
  y vuelve al orden anterior. Sin probar todavía en RG real el
  cambio de botones.

- La v1.9 es un pase de rendimiento (Smok notó que iba un
  pelín lento en la RG). El modo normal ya no lleva el coste del
  diagnóstico: log del motor a nivel info en vez de debug (antes
  escribía y hacía flush de una línea por textura en la SD),
  logging de gl4es apagado, y sin gltest ni listados de
  dispositivos/librerías en cada arranque. Si el primer intento
  falla antes de crear ventana, los reintentos reactivan todo el
  diagnóstico automáticamente; también puedes forzarlo creando el
  archivo vacío `frogatto/conf/debug-on`. Se activa además el
  interruptor de calidad del propio módulo
  (`--low-end-system=true`: shader de líquidos más barato y
  menos segmentos en la espuma; es lo único que ese interruptor
  cambia en este módulo) y opciones de gl4es
  `LIBGL_BATCH=1` (fusiona dibujos pequeños consecutivos),
  `LIBGL_NOERROR=1` y `LIBGL_RECYCLEFBO=1`. El vsync se queda
  como estaba: Anura ya pide late-swap-tear a SDL y su ritmo de
  frames con vsync no entra en espiral si un frame llega tarde;
  quitarlo daría tearing en el panel fbdev. La ventana virtual
  sigue 800×600 porque es el área de juego diseñada (lo que se
  ve del nivel y el HUD), ya escalada al lienzo 640×480:
  reducirla recortaría la vista, no ahorraría relleno.
  Para comparar con números, crea archivos vacíos en
  `frogatto/conf/`: `show-fps` (contador FPS en pantalla),
  `no-vsync` (vsync fuera, puede dar tearing), `textures16`
  (texturas de 16 bits, mitad de ancho de banda, posible
  banding de color) o `no-low-end` (shader de líquidos completo
  otra vez). Sin probar todavía en RG real el efecto conjunto.

- La v1.9 **rompió el arranque** en la RG real: segfault tras
  crear ventana/canvas y cargar el nivel (39 s), al llegar a los
  primeros frames. Eso apunta a las opciones de dibujo de gl4es
  (`LIBGL_BATCH` el principal sospechoso, luego
  `LIBGL_RECYCLEFBO`) o a la variante low-end del shader de
  líquidos; el log a nivel info no puede tumbar el render.
- La v2.0 vuelve al comportamiento de la v1.8 que funcionaba y
  conserva solo lo seguro de la v1.9: log del motor a nivel
  info y sin diagnóstico pesado en cada arranque (se reactiva
  solo si el primer intento muere antes de ventana, o con
  `frogatto/conf/debug-on`). `LIBGL_BATCH`, `LIBGL_NOERROR`,
  `LIBGL_RECYCLEFBO` y `--low-end-system` quedan **opt-in**:
  crea archivos vacíos `frogatto/conf/libgl-batch`,
  `libgl-noerror`, `libgl-recyclefbo` o `low-end`, de uno en
  uno, si quieres probar cuál era el culpable. Sin probar
  todavía en RG real.
