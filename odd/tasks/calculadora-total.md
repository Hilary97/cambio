# Calculadora en el total a cobrar

Operadores en el propio keypad para calcular el total a cobrar sin salir de la app.
Rama `feat/calculadora-total`. Toca `CambioCore` (API pública) y `KeypadView`.

## Specs

- **S1** Pedido original (verbatim): «podramos a gregar la funcionalidad de calculadora cuando estamos colocando el numero de total de cobrar ??»
- **S2** Forma elegida (verbatim de la opción aceptada): «Operadores en el mismo teclado» — «`+` `−` `×` `÷` y `=` en el teclado; el campo muestra la operación en curso y el resultado entra al apretar `=`». Autorización: «si».
- **S3 · Alcance.** Solo el campo `total`. `received` y las personas no ganan operadores ni expresión: su entrada sigue siendo exactamente la de hoy.
- **S4 · El campo nunca guarda una expresión a medias.** `totalText` sigue siendo siempre un monto legible o vacío, porque `totalCents`, `paymentStatus`, `shares` y el vuelto se derivan de él. La expresión vive aparte, en el store. Mientras hay una expresión abierta el total vale vacío: el panel dice que falta el total en vez de mostrar el vuelto de un total viejo.
- **S5 · Aritmética en centavos, sin `Double`.** `+` y `−` leen el operando como pesos enteros, porque los dígitos del keypad son pesos (`150` = `$150.00`). `×` y `÷` lo leen como cantidad de veces: `150 × 3` = `$450.00`, `150 ÷ 3` = `$50.00`. La división es entera y trunca hacia abajo, igual que `Money.roundDownToPeso`. Ejemplos: `150 + 89 + 45 =` → `$284.00`; `150 × 3 =` → `$450.00`; `100 ÷ 3 =` → `$33.33`.
- **S6 · El resultado tiene que poder seguirse escribiendo.** Tras `=`, un resultado sin centavos se escribe como dígitos pelados (`450`) y no como `450.00`, porque un valor con dos decimales ya no acepta dígitos y dejaría el campo muerto. Un resultado con centavos sí se escribe con sus dos decimales (`450.50`). El límite es el mismo que ya impone `parseAmount`: 12 dígitos enteros.
- **S7 · Fallos que no escriben nada.** No se resuelve una división entre cero, ni un resultado negativo (`89 − 150`), ni uno mayor a lo que `parseAmount` acepta. El campo anuncia «No se puede dividir entre cero.», «El resultado no puede ser negativo.» o «El resultado es demasiado grande.» y el total queda como estaba. Un dígito o `⌫` sale del fallo y vuelve a editar el operando.
- **S8 · Cadena y salidas.** Cada operador cierra la anterior: `150 + 89 + ` muestra `239 + `. Repetir el operador sin operando solo lo reemplaza (`150 + ×` queda en `150 ×`). `150 + =` no hace nada y la tecla `=` se apaga mientras falte el operando. `🗑` cierra la expresión y limpia el total; `⌫` borra un dígito del operando.
- **S9 · Teclado y feedback.** Una tira de cinco teclas arriba de la grilla: `÷`, `×`, `−`, `+`, `=`. La tira **conserva su lugar en toda pantalla** y se apaga entera —teclas opacas al 45%, como la tecla verde cuando una persona no cubrió su parte— mientras el keypad no apunta al total; aparecer y desaparecer movería los dígitos bajo el pulgar. La grilla de cuatro columnas, `00`, la columna de acciones y la tecla verde no cambian. Las teclas de operación usan el celeste del campo activo, no el verde de avance. Mismo `PressableStyle` y toque háptico ligero que el resto del teclado.

## Tasks

- [x] T1 · doc + rama `feat/calculadora-total` · inline · sin commit propio
- [x] T2 · S5,S6,S7 · `CambioCore/Calculator` + `Money.editableInput` + `CalculatorTests` · inline · RED (`cannot find 'Calculator' in scope`) → `swift test` 113 tests en 7 suites en verde
- [x] T3 · S3,S4,S8 · `CambioStore`: expresión aparte del total, ruteo del keypad, cierre y fallos + `CambioStoreCalculatorTests` (incluye la no-regresión de `received` y personas) · inline · RED (`applyCalculatorOperation` inexistente) → una falla real encontrada por los tests (`resetOperation` no cerraba la expresión) → `swift test` 125 tests en 8 suites en verde
- [x] T4 · S9,S4 · `CambioCopy` (línea, motivos, etiquetas de accesibilidad) + tira de operadores en `KeypadView` + `AmountCard.isExpression` + `totalDisplayText` en `RootView` · inline · `xcodebuild` → `BUILD SUCCEEDED` (toolchain de Xcode, sin `DEVELOPER_DIR` el `xcodebuild` del sistema es el de CommandLineTools y no compila iOS)
- [x] T5 · README + log · inline · 4 commits en `feat/calculadora-total` (`55e2434`, `b400da3`, `dfd753c`, `68371a3`)
- [x] T6 · verificación independiente `gentle-ai-verify` (`mwmdvexk-1-p9v1`, `Risk: item 3`) · S3–S8 cubiertas, suite 125 en verde, diferencial de 22 escenarios idéntico contra `674c1b7` · hallazgos: desviación S9 (la tira se apaga en vez de desaparecer), `appendDecimalSeparator` descartaba la expresión en silencio, `canResolveCalculation` quedaba vivo fuera del total, y el rechazo se dibujaba como un número · sin bloqueantes
- [x] T7 · los cuatro hallazgos + `CalculatorRegressionTests` (7 tests) · inline · RED (`isCalculatorFailure` inexistente) → `swift test` 132 tests en 9 suites en verde → `BUILD SUCCEEDED`

## Entrega

913 líneas propias en 6 commits, cada uno por debajo de las ~400 (306 / 288 / 98 / 42 / 173 /
20). El feature entero pasa ese umbral, así que si se quiere un PR de tamaño revisable conviene
encadenar tres:

- **PR 1** · `55e2434` · el motor de cálculo y sus tests.
- **PR 2** · `b400da3` · la integración en el store, con la no-regresión de `received` y personas.
- **PR 3** · `4b1a411`, `dfd753c`, `68371a3`, `20cef00` · los guards que encontró la revisión, la
tira de operadores, la tarjeta del total y los docs.

Push, PR y merge quedan a decisión del humano.

## Log

- **L1** (pedido del humano, verbatim): «podramos a gregar la funcionalidad de calculadora cuando estamos colocando el numero de total de cobrar ??»
- **L2** (decisión del humano, verbatim de la opción elegida): «Operadores en el mismo teclado» — «`+` `−` `×` `÷` y `=` en el teclado; el campo muestra la operación en curso y el resultado entra al apretar `=``.
- **L3** (autorización, verbatim): «si».
- **L4** (decisión del padre): la expresión no entra en `totalText`. `totalCents`, `paymentStatus`, `shares`, `Split` y `Change` se derivan del texto del total, así que un `totalText` con `150 + 89` los rompería todos; manteniéndolos válidos, el resto del dominio no se toca (S4).
- **L5** (decisión del padre): `×` y `÷` leen el operando como cantidad de veces y no como pesos, porque `× 300` como `$3.00` haría inútil la tecla (S5).
- **L6** (decisión del padre): el resultado sin centavos se escribe como dígitos pelados para que el keypad lo pueda seguir extendiendo (S6).
- **L7** (desviación corregida en la spec, no en el código): al implementar la tira de operadores quedó siempre presente y apagada fuera del total, en vez de aparecer y desaparecer. La spec S9 decía «visible solo cuando el keypad apunta al total»; se corrigió la spec porque el motivo de la implementación es más fuerte: la grilla no puede moverse bajo el pulgar entre un campo y otro.
- **L8** (hallazgos de la verificación independiente, todos atendidos en T7): `appendDecimalSeparator` era el único camino que destruía una expresión abierta en silencio; `canResolveCalculation` respondía `true` fuera del total y solo el `.disabled` de la vista evitaba el disparo; el rechazo se dibujaba con la tipografía de un monto y sin el rojo de error. Los tres se arreglaron en el store y en la tarjeta, no en la vista del keypad.
