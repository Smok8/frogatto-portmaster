# 🐸 Frogatto & Friends — PortMaster y Android

![Portada](screenshots/cover.png)

Ports no oficiales de **Frogatto & Friends** (módulo 5.1, motor
[Anura](https://github.com/anura-engine/anura)) hechos por **Smok**
para consolas portátiles, con la traducción española completada al
100 % (3.410/3.410 cadenas; la oficial estaba al 43 % desde 2013).

Un plataformas de acción-aventura 2D con un pixel art precioso:
Frogatto, una rana que se gana la vida como aventurero, explora
bosques, cuevas y ciudades, come enemigos con la lengua y los escupe
contra otros, con niveles enormes, jefe final e historia completa.

## 🖼️ Capturas in-game

|  |  |  |
| :---: | :---: | :---: |
| <a href="screenshots/screenshot-1.png"><img src="screenshots/screenshot-1.png" width="260" alt="Golden Glen"></a><br>Golden Glen | <a href="screenshots/screenshot-2.png"><img src="screenshots/screenshot-2.png" width="260" alt="Crevice Village"></a><br>Crevice Village | <a href="screenshots/screenshot-3.png"><img src="screenshots/screenshot-3.png" width="260" alt="Foreboding Forest"></a><br>Foreboding Forest |
| <a href="screenshots/screenshot-4.png"><img src="screenshots/screenshot-4.png" width="260" alt="Moonlit Ramparts"></a><br>Moonlit Ramparts | <a href="screenshots/screenshot-5.png"><img src="screenshots/screenshot-5.png" width="260" alt="Jefe avión"></a><br>Jefe avión | <a href="screenshots/screenshot-6.png"><img src="screenshots/screenshot-6.png" width="260" alt="Gruta de Frogatto"></a><br>Gruta de Frogatto |

Haz clic en una miniatura para verla a tamaño completo.

Capturas oficiales del juego (© equipo Frogatto, CC BY-NC-SA 4.0,
desde [frogatto.com/screenshots](https://frogatto.com/screenshots/)),
ilustrativas: en consola se ve a 640×480.

## 📦 Descargas

En [Releases](../../releases):

- **PortMaster v2.5** — `frogatto-v2.5.zip` completo (486 MB) y
  parches desde v2.0 (1,1 MB) y desde v2.4 (17 KB).
- **Android v0.8** — `frogatto-android-v0.8.apk` (503 MB, arm64).

## 🎮 PortMaster v2.5 (RG40XX H / Knulli, 640×480)

- Probado en RG40XX H con Knulli Firefly; compatible con firmware
  nuevo y viejo (usa la librería C++ del sistema si es moderna y las
  incluidas si es un Knulli viejo).
- **Stable30 por defecto**: render a 30 fps estables (lógica a 60),
  28-30 fps jugables sin bajones; fps libres creando el archivo vacío
  `frogatto/conf/no-stable30`.
- Optimizado para consolas de 1 GB / ~1,5 GHz: low-end y texturas de
  16 bits por defecto, reversibles.
- Juego completo dentro del zip, en español, guardados dentro del port.

**Instalación:** copia `frogatto-v2.5.zip` a `ports/autoinstall`
(Knulli: `/userdata/roms/ports/autoinstall`, ROCKNIX:
`/roms/ports/autoinstall`), abre PortMaster y lanza
**Frogatto & Friends** desde Ports. En el título, camina hasta la
puerta «Nuevo juego» y pulsa arriba.

**Si ya lo tienes:** el parche se descomprime encima de tu carpeta
`ports/` sobrescribiendo (NO va en autoinstall). Desde v2.1/v2.2/v2.3
o si dudas, instala el completo por autoinstall.

**Controles:** cruceta/stick moverse (arriba hablar y puertas, abajo
agacharse), **A** saltar/confirmar, **B** lengua/cancelar, **Y**
ataque, **X** correr, **Start** menú/pausa, **Select+Start** salir.

Detalle completo en [`portmaster/README.md`](portmaster/README.md) y
el cómo se hizo, versión a versión, en
[`portmaster/COMO-SE-HIZO.md`](portmaster/COMO-SE-HIZO.md).

## 📱 Android v0.8 (arm64)

- Motor Anura compilado nativo (SDL2 + GLES), sin emulación.
- Probado en Retroid Pocket 5 OLED a **60 fps**; en 16:9 la partida
  ensancha sin deformar (menús 4:3, como están diseñados).
- Mando físico recomendado; controles táctiles de respaldo que se
  ocultan solos al conectar un mando.
- Firmado con clave debug (instalación manual, no Play Store).

**Instalación:** abre el APK con el gestor de archivos (permite
«instalar apps desconocidas») o `adb install -r`. Primer arranque:
extrae los datos del juego (deja ~1,2 GB libres). Actualizar:
instalar encima sin borrar datos; los guardados se conservan.

Detalle en [`android/README.md`](android/README.md) y
[`android/COMO-SE-HIZO.md`](android/COMO-SE-HIZO.md).

## 🇪🇸 Traducción

La traducción española completada está en
[`traduccion/es.po`](traduccion/es.po) (3.410/3.410), con el informe
en [`traduccion/TRADUCCION-ES.md`](traduccion/TRADUCCION-ES.md).
Sirve también para el juego de escritorio.

## 📚 Cómo se hizo

- [`portmaster/COMO-SE-HIZO.md`](portmaster/COMO-SE-HIZO.md) — historia
  v1→v2.5: gl4es/EGL en Mali fbdev, shaders GLSL ES, runtime C++
  condicional, stable30…
- [`android/COMO-SE-HIZO.md`](android/COMO-SE-HIZO.md) y
  [`android/PARCHES.md`](android/PARCHES.md) — SDL en Android,
  AssetManager, táctiles, nado…
- [`docs/APRENDIZAJE.md`](docs/APRENDIZAJE.md) — lecciones destiladas.
- [`BUILD.md`](BUILD.md) y [`ESTADO.md`](ESTADO.md) — compilación,
  estado de pruebas y hashes.

## ⚖️ Licencia

Motor Anura: zlib. Juego: CC BY 3.0 en general, con niveles,
personajes, tiles, sonidos y música en **CC BY-NC-SA 4.0**:
compártelo gratis, con atribución y **sin uso comercial**, manteniendo
la misma licencia. Textos completos y atribución en
[`comun/licenses/`](comun/licenses/).

🔗 Juego original: https://github.com/frogatto/frogatto
🔗 Motor Anura: https://github.com/anura-engine/anura
📣 Canal: https://t.me/smok008
