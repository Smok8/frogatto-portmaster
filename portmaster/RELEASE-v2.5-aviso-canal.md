# Aviso canal — Frogatto v2.5

✅ Listo para publicar cuando Smok dé el visto bueno final
(stable30 ya probado en su RG: 28-30 fps jugables; sigue
pendiente el log de su amigo en Knulli viejo para el modo
BUNDLED, y ROCKNIX sin confirmar en hardware). Copia y pega
desde la línea siguiente, con `frogatto-v2.5.zip` adjunto.

---

🐸 **Frogatto & Friends v2.5 para PortMaster — español completo y 30 fps estables** 🐸

Plataformas de acción-aventura 2D con pixel art cuidado:
Frogatto, una rana aventurera, explora bosques, cuevas y
ciudades. Juego completo (módulo 5.1, motor Anura) a
640×480.

**Novedades y mejoras:**

- 🇪🇸 **Traducción española completada al 100%**
  (3.410/3.410 cadenas; la oficial estaba al 43% desde 2013
  y salían frases en inglés). Ya no queda texto en inglés.
- 🎞️ **Stable30 por defecto**: render a 30 fps estables
  (lógica a 60), probado en RG a 28-30 fps jugables sin los
  bajones de antes. Para fps libres crea el archivo vacío
  `frogatto/conf/no-stable30`.
- ⚙️ **Optimización para consolas de 1 GB / \~1,5 GHz**:
  shader de líquidos económico (low-end) y texturas de
  16 bits por defecto, reversibles con `conf/no-low-end` y
  `conf/textures32`.
- 🧩 **Compatibilidad firmware nuevo y viejo**: el launcher
  comprueba la librería C++ del sistema; si ya es moderna
  usa la del firmware (ruta que funciona en Knulli Firefly)
  y si es un Knulli viejo usa las librerías incluidas
  (arregla el `GLIBCXX_3.4.32 not found`). El log indica
  `C++ runtime: SYSTEM/BUNDLED`.
- 📦 `port.json` en esquema versión 4 (el correcto para
  autoinstall de PortMaster).
- 🎮 **Botones según etiquetas Nintendo**: A saltar/confirmar,
  B lengua/cancelar, Y ataque, X correr, Start menú,
  Select+Start salir. Mando tipo Xbox: archivo vacío
  `frogatto/conf/no-swap-buttons`.
- Extras en `frogatto/conf/`: `show-fps` (contador FPS),
  `no-identity-shader` y `no-vsync` experimentales.

**Instalación**: copia `frogatto-v2.5.zip` a `autoinstall`
(Knulli: `/userdata/roms/ports/autoinstall`, ROCKNIX:
`/roms/ports/autoinstall`), abre PortMaster y lanza
**Frogatto & Friends** desde Ports. Guardados se conservan.

**Si ya lo tienes instalado**, parche descomprimido encima
de tu carpeta `ports/` sobrescribiendo (NO va en autoinstall),
según tu versión:

- Desde **v2.0**: `frogatto-v2.0-a-v2.5-parche.zip` (1,1 MB,
  combinado: traducción 100%, runtime condicional,
  low-end/texturas16 y stable30 en un solo paso).
- Desde **v2.4**: `frogatto-v2.4-a-v2.5-parche.zip` (17 KB,
  solo stable30 por defecto).
- Desde **v2.1, v2.2 o v2.3, o si dudas de tu versión**:
  instala el zip completo `frogatto-v2.5.zip` por
  `autoinstall` (la v2.1/v2.2 puede crashear en firmwares
  modernos; no te quedes en esas versiones).

Licencia: motor zlib; juego CC BY 3.0 con partes
CC BY-NC-SA 4.0 — compartir sin uso comercial, con atribución.

SHA-256 completo: `ec88162f42598c82468d18e04efa3c2d3d9fda1640dbc3b0822f2e82dc02e9a0`
SHA-256 parche v2.0→v2.5: `d08fb106c4fcc4401d468a6eed2a69996c6559c7e8a420feac21fdd629079d7c`
SHA-256 parche v2.4→v2.5: `03e3a81555aa546de937ea0012a74eda4312ed3943b2f399a4b9aae043786bfd`

Si algo falla, pásame consola, firmware y el `log.txt` de
`ports/frogatto/`. ¡A cazar moscas! 🪰