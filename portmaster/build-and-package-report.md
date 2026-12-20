# Frogatto & Friends PortMaster — informe (2026-12-18)

## Resultado

- `~/workspace/portmaster-frogatto/frogatto-v1.zip`
  509.221.594 bytes (~486 MB), 7.322 entradas,
  SHA-256 `4344794573b1a0b931d477ab1a9fcb8241970c37fca7b55411288f6a581693a7`
- Juego completo dentro (módulo 5.1 + motor Anura), español,
  fullscreen 640×480, mando nativo, guardados en
  `frogatto/conf/.frogatto4/`.
- Smok autorizó expresamente compilar/probar Frogatto y Anura
  pese a las marcas de riesgo de ejecución de ambos repos.
- Nada subido a PortMaster ni GitHub.
- Detalle reproducible en `~/workspace/portmaster-frogatto/COMO-SE-HIZO.md`.

## Fuentes y licencia

- Frogatto `5ae22a16048795b4c1f049022c158b51c5d83a2c`,
  Anura `682c2dc7f1c5cdae1ab8acc4ac8296f12c41a766`.
- Motor zlib; juego CC BY 3.0 general, CC BY-NC-SA 4.0 en niveles,
  personajes, tiles, sonidos, música, historia/diseños/nombres.
  Empaquetable no comercial con atribución; nota NC en README,
  port.json y `frogatto/licenses/ATTRIBUTION.txt`.

## Verificado

- x86_64 (GCC Release+LTO): título en español a 640×480, caminar
  con cruceta virtual, partida real en Bosque Siniestro con HUD.
  Capturas reales = cover/screenshot del zip.
- aarch64 (clang/lld cross, RelWithDebInfo -O3): compila, strip
  17 MB, GLIBC máx 2.38 (preload compat incluido), GLIBCXX 3.4.32.
  patchelf: libOpenGL/libGLX -> libGL.so.1 (gl4es de TORCS v1.2,
  GBM+EGL wrapper, copias reales sin symlinks).
- QEMU aarch64 + Xvfb + Mesa del sysroot: ventana GL 640×480,
  pantalla "Cargando nivel" en español, nivel del título
  construido. FFL bajo QEMU tarda minutos.
- Librerías empaquetadas con licencias: Boost x4, Cairo+pixman+
  fontconfig+expat+X11/xcb, GLEW, GLU, vorbis/ogg, FreeType,
  png16, zlib, brotli, bsd/md, bz2, compat glibc, gl4es.
  Del CFW: SDL2/image/mixer/ttf, libstdc++, libm, libc.
- Zip: unzip -t OK, bash -n OK, port.json name=frogatto-v1.zip
  version=2 porter Smok, gameinfo ./frogatto/cover.png,
  cover/screenshot PNG 640×480 raíz y dentro, cero symlinks,
  sin logs, ejecutables dentro del zip, layout simulado.

## Sin probar

- RG40XX H real: arranque gl4es/KMSDRM en Knulli Firefly (con
  gl4es bajo QEMU/X11 segfaultea, fuera de su entorno GBM),
  rendimiento 1 GB, audio, tiempo de carga inicial, salida limpia.
- ROCKNIX.
- Si falla en RG: pedir log.txt completo de ports/frogatto/.

## Controles

Cruceta/stick moverse (arriba hablar/puertas, abajo agacharse),
A saltar/confirmar, B lengua/cancelar, Y ataque, X correr,
Start menú/pausa, Select+Start salir.

## v1.3 (2026-12-19)

- v1.2 en RG real: motor arranca y muere creando ventana GL
  (139 sistema EGL, 134 wrapper). Causa: Anura pide contexto
  desktop compat 2.1; Mali fbdev solo crea GLES; sin renderer
  GLES registrado en Anura y null-checks ausentes en GLEW init.
- v1.3: perfil ES2 por `FROGATTO_GL_PROFILE=es`, logs de
  ventana/contexto/GLEW con SDL_GetError, null-checks GL,
  `gltest.aarch64` antes de cada intento, intentos ES2 primero.
- `frogatto-v1.3.zip` 508.268.698 bytes SHA-256
  `e09a9525b5173a27e18e000a8483fb8ec2012fb92a98a538de9ff7067ef52913`;
  parche v1.2->v1.3 6.379.204 bytes SHA-256
  `6de748e3ad1328ce9cfb550c7006422b791b3c55d376f4f120ff7f1bfac34b39`.
- Verificado QEMU dummy gltest, zip/layout/symlinks/ejecutables.
  Sin probar RG real (Mali fbdev), ROCKNIX, rendimiento, audio.

## v1.4 (2026-12-19)

- v1.3 en RG real: intento 2 ES2+wrapper gl4es crea ventana/
  contexto Mali-G31, swap OK, muere compilando blur7_fs por
  vec2*int en GLSL ES. Sistema EGL segfault antes de ventana.
- v1.4: float(index-7) en los 3 generadores blur + auditoría
  int/float en shaders motor/datos, wrapper primero en launcher.
- frogatto-v1.4.zip SHA-256
  274df6f8ea5b4183ae738b0788295d7e2d4a16e22c82b7d4ca17cc67af34c42d;
  parche v1.3->v1.4 (7 ficheros) SHA-256
  cc52a11afbba49cea0b321a3fc1a210f0cad1884d4e5e28dbd3708efec998916.
- Verificado zip/layout/symlinks/ejecutables/bash -n. Sin probar RG.

## v1.5 (2026-12-19)

- v1.4 en RG: pasa blur7, aborta alphaizer_fs S0020 subscript too
  big: gl_FragData[1] MRT, Mali-G31 GLES2 un solo draw buffer.
  Único uso comentado (drop-shadow CSS) pero compila al arrancar.
- v1.5: alphaizer a gl_FragColor único; auditoría 59 shaders
  motor+módulo compilados GLSL ES 1.00 en Mesa GLES2/Xvfb
  (work/validate-shaders.py + work/glvalidate.c): 58/59 OK, único
  fallo font_shader_vs_layout no usado sin GL3.2. Corregidos
  array constructors líquidos, vec3(0)/*2, 1-fb_color shadow,
  globales marching_ants a main().
- frogatto-v1.5.zip 508.659.089 bytes SHA-256
  9c7190e5ac57c3d012e2f130476f4d45e8401a2c4409c3fa4c641ac0d76c3ce3;
  parche v1.4->v1.5 6.388.336 bytes SHA-256
  4ee67e26e13dc3429ab72ac5383fa2cadf0c67fa66ffa95038089d22436adc3f.
- Verificado zips/symlinks/ejecutables/cover/bash -n. Sin probar
  RG real, ROCKNIX, rendimiento, audio.
