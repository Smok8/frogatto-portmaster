# Post Telegram — Frogatto Android v0.8

⚠️ No publicar todavía: falta que Smok confirme la v0.8 en su Retroid (reextracción conservando guardados y traducción completa). La v0.7 sí está confirmada: 60 fps en Retroid Pocket 5 OLED y nado corregido (19-12-2026). Prueba en Ayaneo Pocket Air Mini 4:3 pendiente.

---

🐸 **Frogatto & Friends para Android v0.8** (19-12-2026)

Port no oficial del plataformas de Frogatto (módulo 5.1 completo, en español completo: traducción terminada, 3.410/3.410 cadenas, ya no salen frases en inglés) para consolas Android arm64 con mando. Motor Anura compilado nativo (SDL2 + GLES), sin emulación. Probado y jugable en Retroid Pocket 5 OLED a **60 fps**, donde se ve perfecto; en la Ayaneo Pocket Air Mini 4:3 aún está pendiente de confirmar.

📺 En pantallas 16:9 la partida ensancha sin deformar (más escenario a los lados, sin estirar al sapo); los menús se ven 4:3, como están diseñados. En una 4:3 debería llenar la pantalla exacta.

🎮 Mando físico recomendado: cruceta/stick moverse y nadar, **A saltar, B lengua, Y ataque, X correr**, Start menú. Si no detecta mando aparecen controles táctiles en pantalla, y se ocultan solos al conectar uno.

📥 Instala `frogatto-android-v0.8.apk` (503 MB) abriéndolo con el gestor de archivos (permite «instalar apps desconocidas» si lo pide) o con `adb install -r`. Solo arm64. En el primer arranque extrae los datos del juego (deja ~1,2 GB libres entre APK y datos); los siguientes van directos. Si vienes de una versión anterior, instala encima sin borrar datos: reextrae los datos del juego y los guardados se conservan.

⚠️ Firmado con clave debug (instalación manual, no Play Store). Si falla, dime consola y versión de Android y pásame el `engine.log` de `Android/data/org.frogatto.android/files/game/`.

SHA-256: `93e7d7645be527ab3a12409c7e7b2efab8d65ac69e112138cd049441ec65c03f`

Juego: https://github.com/frogatto/frogatto
Motor Anura: https://github.com/anura-engine/anura

Contenido del juego en parte CC BY-NC-SA 4.0: compartir gratis, con atribución y sin uso comercial.
