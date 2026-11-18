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
- **S9 · Teclado y feedback.** Una tira de cinco teclas arriba de la grilla, visible solo cuando el keypad apunta al total: `÷`, `×`, `−`, `+`, `=`. La grilla de cuatro columnas, `00`, la columna de acciones y la tecla verde no cambian. Mismo `PressableStyle` y toque háptico ligero que el resto del teclado.

## Tasks

- [x] T1 · doc + rama `feat/calculadora-total` · inline · sin commit propio
- [x] T2 · S5,S6,S7 · `CambioCore/Calculator` + `Money.editableInput` + `CalculatorTests` · inline · RED (`cannot find 'Calculator' in scope`) → `swift test` 113 tests en 7 suites en verde
- [x] T3 · S3,S4,S8 · `CambioStore`: expresión aparte del total, ruteo del keypad, cierre y fallos + `CambioStoreCalculatorTests` (incluye la no-regresión de `received` y personas) · inline · RED (`applyCalculatorOperation` inexistente) → una falla real encontrada por los tests (`resetOperation` no cerraba la expresión) → `swift test` 125 tests en 8 suites en verde
- [x] T4 · S9,S4 · `CambioCopy` (línea, motivos, etiquetas de accesibilidad) + tira de operadores en `KeypadView` + `AmountCard.isExpression` + `totalDisplayText` en `RootView` · inline · `xcodebuild` → `BUILD SUCCEEDED` (toolchain de Xcode, sin `DEVELOPER_DIR` el `xcodebuild` del sistema es el de CommandLineTools y no compila iOS)
- [ ] T5 · README + log · inline
- [ ] T6 · verificación independiente (`Risk: item 3`)

## Log

- **L1** (pedido del humano, verbatim): «podramos a gregar la funcionalidad de calculadora cuando estamos colocando el numero de total de cobrar ??»
- **L2** (decisión del humano, verbatim de la opción elegida): «Operadores en el mismo teclado» — «`+` `−` `×` `÷` y `=` en el teclado; el campo muestra la operación en curso y el resultado entra al apretar `=``.
- **L3** (autorización, verbatim): «si».
- **L4** (decisión del padre): la expresión no entra en `totalText`. `totalCents`, `paymentStatus`, `shares`, `Split` y `Change` se derivan del texto del total, así que un `totalText` con `150 + 89` los rompería todos; manteniéndolos válidos, el resto del dominio no se toca (S4).
- **L5** (decisión del padre): `×` y `÷` leen el operando como cantidad de veces y no como pesos, porque `× 300` como `$3.00` haría inútil la tecla (S5).
- **L6** (decisión del padre): el resultado sin centavos se escribe como dígitos pelados para que el keypad lo pueda seguir extendiendo (S6).
