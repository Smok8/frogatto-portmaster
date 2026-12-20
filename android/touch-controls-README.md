# Controles táctiles de respaldo — Frogatto Android (Anura/SDL2)

Overlay Android en Java puro (sin dependencias, minSdk 21) que se dibuja
encima de `SDLActivity`: cruceta virtual a la izquierda, botones A/B/X/Y a
la derecha, Start/Select arriba en el centro. Es el respaldo para jugar sin
mando físico; si se conecta uno, el overlay se atenúa y desaparece, y
reaparece al desconectarlo.

## Archivos

```
src/main/java/org/frogatto/touch/
  TouchControls.java        instalación + detección de mando físico + persistencia
  TouchControlsView.java    overlay: dibujo, multitouch, zonas seguras
  TouchControlsConfig.java  opacidad, escala, keycodes (documentados)
  KeyInjector.java          inyección de teclas en la Activity de SDL
examples/FrogattoActivity.java
```

## Por qué teclas de teclado y no botones de gamepad

Anura **sondea** el estado, no escucha eventos de gameplay:
`SDL_GetKeyboardState()` y `SDL_GameControllerGetButton()`
(`src/controls.cpp`, `src/joystick.cpp` del motor). Un `KeyEvent` sintético
con `KEYCODE_BUTTON_A` no crea ningún joystick SDL que sondear, así que no
movería nada. En cambio `SDLActivity` traduce los `KeyEvent` de teclado a
`SDL_SendKeyboardKey()`, que actualiza exactamente el estado que Anura lee.
Resultado: cero código nativo, cero joystick virtual, y el overlay funciona
igual en menús (bindings de UI) que en partida.

## Mapeo exacto

Verificado contra `data/controls.cfg` del paquete PortMaster (bindings de
UI) y contra el código de Anura (gameplay: `sdlk[]` en `controls.cpp`,
`joystick::button()` en `joystick.cpp`).

| Botón táctil | Posición | Android `KeyEvent` | SDL | Acción en Anura |
|---|---|---|---|---|
| Cruceta ←/→/↑/↓ | izquierda | `KEYCODE_DPAD_LEFT/RIGHT/UP/DOWN` | `SDLK_LEFT/RIGHT/UP/DOWN` | `left/right/up/down` (juego + UI) |
| **A** | abajo | `KEYCODE_A` | `SDLK_a` | `jump` (salto) + `confirm` (UI) |
| **B** | derecha | `KEYCODE_S` | `SDLK_s` | `tongue` (lengua) + `cancel` (UI) |
| **Y** | arriba | `KEYCODE_D` | `SDLK_d` | `attack` (ataque) |
| **X** | izquierda | `KEYCODE_SHIFT_LEFT` | `SDLK_LSHIFT` | `sprint` (correr) |
| **Start** | arriba centro | `KEYCODE_ESCAPE` | `SDLK_ESCAPE` | `menu` + `cancel`: abre el menú = pausa efectiva |
| **Select** | arriba centro | `KEYCODE_ENTER` | `SDLK_RETURN` | `confirm` alternativo (UI) |

Equivalencia con mando físico (`joystick.cpp`): A=jump, B=tongue, Y=attack,
X=sprint, START=menu, cruceta=DPAD — el rombo táctil usa las mismas
posiciones que un mando tipo Xbox, igual que en el port de PortMaster
(A salto, B lengua, Y ataque, X correr).

Notas:

- La pausa "de teclado" de Anura es Ctrl+P (`controls.cfg`); no se usa:
  Escape abre el menú, que es lo que hace Start en un mando. Si se quiere
  pausa sin menú, habría que inyectar la combinación Ctrl+P en
  `TouchControlsConfig.keyStart`… no cabe en un solo keycode: tocaría
  extender `KeyInjector`. No recomendado.
- Si el usuario remapea teclas en las preferencias de Anura
  (`keys_<acción>` en `preferences.cfg`), el overlay sigue inyectando las
  teclas por defecto. Los keycodes son configurables en
  `TouchControlsConfig` por si se decide fijar un remapeo en el APK.
- Select no tiene acción propia en Anura; Enter/confirm es lo más útil
  (diálogos). Reasignable en la config.

## Integración (5 minutos)

1. Copiar `src/main/java/org/frogatto/touch/` al módulo app del proyecto
   Android (o añadir esta carpeta como source set).
2. En la Activity principal, tras `super.onCreate()`:

   ```java
   touchControls = TouchControls.install(this);
   ```

   Ver `examples/FrogattoActivity.java` completo (incluye `releaseAll()`
   en `onPause()` y `uninstall()` en `onDestroy()`).
3. Manifest: nada especial. Recomendado para el juego en apaisado:

   ```xml
   <activity android:name=".FrogattoActivity"
       android:screenOrientation="sensorLandscape"
       android:configChanges="orientation|screenSize|keyboardHidden" />
   ```

   Sin permisos nuevos (la háptica usa `performHapticFeedback`, que no
   requiere `VIBRATE`).

## Comportamiento

- **Multitouch real**: cada `pointerId` se sigue por separado — cruceta
  mantenida + salto a la vez, o correr (X) + saltar (A). La cruceta admite
  diagonales (umbral 0,38) y deslizar el dedo sin levantar para cambiar de
  dirección; zona muerta central ~0,28R. Los botones quedan capturados por
  su dedo hasta soltar.
- **Mando físico**: `InputManager.InputDeviceListener` + escaneo inicial de
  `InputDevice.getDeviceIds()` (fuentes `SOURCE_GAMEPAD` o
  `SOURCE_JOYSTICK`, no virtuales). Al conectar: suelta todas las teclas,
  fundido de 250 ms y `GONE`. Al desconectar: reaparece con fundido.
  Desactivable con `config.hideWhenGamepadConnected = false` (el overlay se
  queda visible aunque haya mando).
- **Zonas seguras**: respeta insets de barras del sistema, cutout
  (API 28+/30+) y margen configurable (`edgeMarginDp`, 18 dp por defecto).
  Start/Select van arriba en el centro, lejos de esquinas y del HUD.
- **Opacidad configurable**: `touchControls.setOpacity(0.05f..1.0f)` en
  caliente y persistida en SharedPreferences (`frogatto_touch`); también
  escala `setScale(0.6f..1.6f)`. Los valores guardados mandan sobre los de
  la config al instalar.
- **Sin teclas pegadas**: `releaseAll()` al ocultar, al perder el foco de
  ventana, en `ACTION_CANCEL` y al desinstalar; el ejemplo lo llama también
  en `onPause()`.
- **Toques fuera de los controles** devuelven `false` y llegan a la
  superficie SDL de debajo, para no romper los menús táctiles del motor
  (Anura trae esquemas táctiles propios en `data/control_schemes.cfg`;
  si se activan, conviene desactivar este overlay o viceversa).
- Háptica breve al pulsar (desactivable, `config.haptics`).

## Pendiente de verificar en dispositivo (spike)

- Que la versión de `SDLActivity` usada reenvía `dispatchKeyEvent` a la
  superficie SDL (es el comportamiento estándar de SDL2; si no, alternativa
  documentada en `KeyInjector`: `SDLActivity.onNativeKeyDown/Up` directo).
- Que Anura en Android no fuerza su propio esquema táctil
  (`control_schemes.cfg` / `touch_controls.cfg` del módulo): si lo hace,
  decidir cuál de los dos manda para no duplicar botones.
- `preferences::use_joystick()` y el remapeo de teclas por defecto en el
  primer arranque del APK.
- Sensación en mano: tamaño de cruceta (R 62 dp), rombo (R 30 dp,
  separación 66 dp) y opacidad por defecto (0,55) son valores de partida.
- Limitación conocida: si el *primer* dedo cae fuera de los controles, el
  gesto entero va a SDL y un segundo dedo sobre un botón no se captura
  (consecuencia de dejar pasar los toques ajenos). El caso normal
  —primer dedo en cruceta/botón, segundo en otro control— funciona.
- Código revisado a mano pero **sin compilar**: en esta VM no hay JDK ni
  android.jar. Compilar al integrarlo en el proyecto del spike.
