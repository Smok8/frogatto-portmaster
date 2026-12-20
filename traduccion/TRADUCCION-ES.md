# Frogatto & Friends 5.1 — auditoría de la traducción al español

Fecha: 2026-12-19. Datos auditados: `assets/game.zip` del APK Android v0.7
y `frogatto-v2.1.zip` de PortMaster. Ambos llevan exactamente el mismo
fichero de traducción:

- `modules/frogatto4/locale/es/LC_MESSAGES/es.po`
- 523.688 bytes, SHA-256
  `e928bc03b33e8e58452e2b23924ea5cbe59bb63c7a756a862c6da7d81feadd07`

Es decir: no es un fallo del port Android ni de PortMaster. Las frases en
inglés vienen de la traducción oficial incompleta que trae el propio juego.

## Respuesta corta

Sí, es la traducción. La española es antigua e incompleta: la cabecera del
`.po` dice `PO-Revision-Date: 2013-04-26`, mientras que la plantilla de
cadenas es de 2023 (`POT-Creation-Date: 2023-10-24`). El contenido añadido
o reescrito después de 2013 nunca se tradujo, y el motor, cuando no
encuentra traducción, muestra el texto original en inglés
(`i18n::tr()` en `anura-src/src/i18n.cpp` devuelve el `msgid` tal cual;
los `msgstr ""` vacíos ni siquiera se guardan en el catálogo).

## Cobertura medida

Catálogo `es.po` completo (incluye motor, changelog y metadatos):

| | Cadenas | Palabras del original |
|---|---:|---:|
| Total | 3.396 | 29.103 |
| Traducidas | 1.469 (43,3 %) | 11.501 (39,5 %) |
| Sin traducir (`msgstr ""`) | 1.927 (56,7 %) | 17.602 (60,5 %) |

Cadenas realmente presentes hoy en los datos del juego (marcadas con
`~texto~` en los `.cfg` del módulo 5.1):

| | Cadenas únicas |
|---|---:|
| Total en datos | 3.133 |
| Traducidas | 1.212 (38,7 %) |
| En el `.po` pero vacías | 1.789 |
| Ni siquiera están en el `.po` | 132 |

Las 132 que no están en el catálogo son cadenas nuevas o con comillas
incrustadas que la extracción de 2023 no recogió; también salen en inglés.

No es un problema solo del español: alemán, francés, italiano, portugués
de Brasil y chino rondan el mismo 43 % (misma plantilla, traducciones de
la misma época). El catalán va peor (13,7 %).

## Dónde se nota

Cobertura por zona (primera referencia de cada cadena):

| Zona | Traducidas |
|---|---:|
| Menús principales / títulos (General, Arcade) | 100 % |
| Logros | 30/32 (93,8 %) |
| Cueva (Cave) | 16/17 (94,1 %) |
| Mazmorra (Dungeon) | 460/557 (82,6 %) |
| Costa (Seaside) | 563/840 (67,0 %) |
| Motor C++ (menús de sistema) | 24/37 (64,9 %) |
| Bosque (Forest) | 175/1.328 (13,2 %) |
| Objetos e inventario (`items.cfg`) | 10/102 (9,8 %) |
| Enemigos y descripciones de objetos | 10/226 (4,4 %) |

Patrón claro: lo que existía en la versión antigua (títulos, costa,
mazmorra) está mayormente en español; el bosque reescrito/ampliado, los
objetos nuevos y las descripciones tipo bestiario están casi todo en
inglés. Por eso "de vez en cuando" sale una frase en inglés, y cada vez
más a medida que se avanza por contenido nuevo.

### Ejemplos representativos sin traducir

Menús de sistema (motor):

- `Item`, `Sprint` (pantalla de controles)
- `Video Options...`, `Return to Lobby` (pausa)
- `Windowed mode`, `No synchronisation`, `Synchronised to retrace`,
  `Late synchronisation`, `Unable to enumerate video modes`
- `No items`, `File already exists.`, `Overwrite Y/N?`

Objetos e inventario (casi todo):

- `Fizbit's Field Guide`, `Mother Lode Stone`, `Partial Heart Container`
- "A set of secret techniques and exercises that lengthen your tongue…"
- "A possibly-magical map that automatically tracks what you've explored."
- "This talisman provides a noticable boost to your mana regen rate…"

Diálogos de niveles nuevos:

- "Yeah, if you want to get killed, be my guest. Go ahead and try."
- "There's the intruder! <em>GET HIM!</em>"
- "Well, at least I'll die doing what I love…"
- "Hi, I'm Frogatto. And you are…?" (ni siquiera está en el catálogo)

Descripciones de enemigos/objetos (bestiario):

- "Some plants evolved bitter leaves to dissuade predators from eating
  them… The Wallbloom has a significantly more proactive defence
  mechanism."
- "Dusk! With a creepy, tingling sensation, you hear the fluttering of
  leathery wings! <em>Bats!</em>…"

## Ojo: traducciones "fuzzy" que el motor usa igual

Hay 275 entradas marcadas `#, fuzzy` (traducción dudosa heredada de una
cadena parecida). El parser PO propio de Anura ignora los comentarios, así
que las carga como si fueran buenas. Algunas son incorrectas, por ejemplo:

- `Select video options:` → "Selecciona Ranura:"
- `Fullscreen Windowed` → "Arreglado en modo de pantalla completa
  (Mac/Windows)."
- `Ice Corona Talisman` → "talismán de maná menor"
- `Cancel` → "(cancelar)"

También hay 9 traducciones con marcadores `${...}` que no coinciden con
el original (p. ej. `${level.player.score}` traducido como
`${level.player.vars.score}`), herencia de versiones viejas.

## ¿Se puede completar sin romper nada?

Sí, y es de lo más seguro de tocar en este juego:

- El `.po` es texto plano que el motor lee en tiempo de ejecución; no hay
  que recompilar ni el motor ni el APK. Basta sustituir el fichero en
  `game.zip` (Android, con re-extracción por sello de datos conservando
  guardados) y en el zip de PortMaster.
- Si una cadena queda vacía, el motor cae al inglés: completar es
  incremental y sin riesgo de romper partidas.
- Restricciones a respetar al traducir:
  - No tocar los `msgid` (deben coincidir carácter a carácter).
  - Conservar marcadores `${...}` (4 cadenas vacías los llevan),
    etiquetas `<em>...</em>` (158) y saltos de línea `\n` (887), que
    marcan el ancho de la caja de diálogo.
  - El parser de Anura solo acepta escapes `\n \t \0 \' \" \\`; cualquier
    otro hace saltar una aserción al cargar.
  - Longitud: la fuente bitmap de diálogo es estrecha; el español tiende
    a alargar, conviene frases cortas y revisar en pantalla las cajas
    más justas.
  - Revisar las 275 `fuzzy` y los 9 marcadores desajustados de paso.

Volumen de trabajo: 1.927 cadenas vacías, unas 17.600 palabras, más las
132 fuera de catálogo. Es mucho para una sentada, pero perfectamente
abordable por lotes con revisión. Orden sensato por impacto visible:

1. Menús de sistema (13 cadenas) + objetos/inventario (92) + componentes
   de GUI: poco texto, se ve constantemente.
2. Diálogos del bosque (la zona inicial y la peor cubierta, 13,2 %).
3. Resto de diálogos (costa/mazmorra) y descripciones de
   enemigos/objetos.
4. Revisión de `fuzzy` y marcadores.

Nota de licencia: el contenido de Frogatto es en parte CC BY-NC-SA 4.0;
una traducción completada se puede compartir sin uso comercial y con
atribución, igual que los ports actuales. Sería además aportable al
proyecto original (el `.po` es el formato que usa upstream).

## Conclusión

Las frases en inglés no son un fallo de nuestros ports: la traducción
oficial al español quedó congelada en 2013 y cubre solo ~39 % de las
cadenas actuales del módulo 5.1. Se puede completar editando un único
fichero de texto, sin recompilar, y aplicarlo a la vez en Android y en
PortMaster. No se ha generado APK nuevo en esta auditoría.

## Completada (2026-12-19, v0.8 / PortMaster v2.2)

Traducción completada a petición de Smok: 1.927 vacías
traducidas, 275 fuzzy revisadas, 9 marcadores corregidos, 14
cadenas fuera de catálogo añadidas. Cobertura 3.410/3.410
(100%). Integrada en Frogatto Android v0.8 y PortMaster v2.2
(completo + parche v2.1→v2.2). Detalle en COMO-SE-HIZO.md.
