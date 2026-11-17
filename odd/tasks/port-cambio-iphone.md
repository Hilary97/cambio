# Port app-cambio a iPhone (SwiftUI)

App nativa iOS del calculador de cambio. Referencia: `~/Downloads/app-cambio` (PWA React).
Proyecto: `~/Downloads/app-cambio-iphone`.

## Specs

- **S1** Pedido original (verbatim): «quiero hacer una app para mi iphone con swift que sea uan iterfax como la app-cambio»
- **S2** Alcance elegido (verbatim de la opción aceptada): «Paridad completa con app-cambio» — «Pantalla principal: total + efectivo + cambio», «Keypad propio fijo abajo (sin teclado del sistema)», «Desglose exacto: 1000/500/200/100/50/20 y monedas 20→0.05», «`Dividir cuenta`: 1–50 personas, centavos sobrantes a los primeros», «`Cobrar` / `Deshacer` por fila + contador `Cobradas n de m`», «Montos en centavos enteros, `parseAmount` con las mismas reglas».
- **S3 · Dinero.** Unidad = centavos enteros, nunca floats. `parseAmount`: quita todos los espacios y todo `$`; vacío → inválido; solo `[0-9.,]`; se descarta un separador final; con ambos separadores el más a la derecha es el decimal y el otro separa miles exigiendo `\d{1,3}(sep\d{3})+`; sin separador todo es entero; con un solo separador, si quedan exactamente 2 partes y la segunda mide 1–2 dígitos es decimal, si no se exige la forma agrupada; entero solo dígitos y hasta 12 dígitos sin ceros a la izquierda; fracción 0–2 dígitos. Válidos: `1500`, `$1,500`, `1500.5`, `1,500.50`, `1.500`(=1500), `1,50`(=1.50), `0.05`, `0.`(=0), `12,5,`(=1250). Inválidos: vacío, `abc`, `-100`, `1.2345`, `1,,500`, `12,3456`. `formatCents`: `$1,500.50`, decimales siempre 2, signo antes del `$` (`-$1,500.00`). `toInputValue`: `1500.00`. Redondeo a múltiplo: `nextMultiple`. Montos rápidos: pasos 50/100/200/500/1000 pesos, solo valores estrictamente mayores al total, sin duplicados, ascendentes.
- **S4 · Desglose.** Escalera descendente: billetes 1000/500/200/100/50/20 y monedas 20/10/5/2/1/0.50/0.20/0.10/0.05. Greedy; el residuo bajo la moneda más chica (0–4 centavos) es `remainderCents` y se informa como «No hay moneda para $X de vuelto». Pago insuficiente se reporta como `shortfallCents`, nunca como cambio negativo. Invariante: suma de filas + residuo = cambio.
- **S5 · Estado de pago.** `waiting` (nada escrito) / `invalid` («Monto no válido») / `short` («Faltan» + monto) / `ready` (incluye cambio 0 = «Pago justo: no hace falta vuelto.»). Por persona: `empty`, `invalid` («Monto inválido.»), `short` («Faltan $X.»), `ready` («Cambio: $X», y «Cobrada · Cambio: $X» si está cobrada). Resumen: `Cobradas n de m`, «Falta cobrar 1 persona.» / «Faltan cobrar N personas.», «Cuenta completa: todas las personas están cobradas.», total de vuelto entregado.
- **S6 · División.** Personas 1–50 por stepper `−`/`+` (sin campo numérico, conteo inválido inalcanzable). División exacta: base = piso(total/personas), el sobrante de centavos va a las **primeras** personas; la suma siempre da el total. Editar el total o la cantidad de personas invalida lo capturado (filas y cobros), porque cambió cada parte.
- **S7 · Keypad.** Único escritor de montos: los campos son de solo lectura y al tocarlos solo apuntan el keypad (no aparece teclado del sistema). Dígitos, `.` (solo uno, sobre vacío escribe `0.`), `⌫` y `Borrar todo`. Tope 12 dígitos y 2 decimales de fracción. `Exacto` escribe el total en recibido; los montos rápidos fijan el recibido; `+$N` suma al recibido. `Cobrar` bloquea la fila hasta `Deshacer` y salta a la siguiente fila pendiente.
- **S8 · Interfaz.** Lienzo slate, tarjetas blancas `rounded-2xl`, acciones `red-700`, cambio en `emerald`, residuo en `amber`, campo activo en `sky`, inválido en `red`, cobrada en `emerald` con leyenda tachada, `tabular-nums` en todo monto, objetivos táctiles ≥44pt, modo oscuro. Regiones: cabecera fija (línea de estado + tarjetas Total y Efectivo/Recibido de persona N), medio desplazable (Dividir cuenta → filas o montos rápidos, panel de resultado) y keypad fijo abajo. Textos exactos: `Total a cobrar`, `Efectivo recibido`, `Recibido de persona N`, `Dividir cuenta`, `Número de personas`, `Persona N · $X`, `Editar`, `Cobrada`, `Cobrar`, `Deshacer`, `Desglose`, `Vuelto`, `Pago justo`, `Nueva operación`, `Entre 1 y 50. Los centavos que sobran van a las primeras personas.`, `Ingresa el total a cobrar para repartir la cuenta.`, `Ingresa el monto recibido.`, `El efectivo recibido todavía no alcanza el total.`, `Revisa los montos: solo números y hasta dos decimales.`, `Ingresa el total y el efectivo recibido para ver el desglose.`, `No hace falta entregar billetes ni monedas.`, `Elige cuántas personas para repartir la cuenta.`

## Tasks

- [x] T1 · S1,S2 · doc + contrato de referencia · inline · sin commit propio
- [x] T2 · S3 · `CambioCore/Money` + tests · commit `724a669`
- [x] T3 · S4 · `CambioCore/Change` + tests · commit `724a669`
- [x] T4 · S5 · `CambioCore/Payment` + tests · commit `724a669`
- [x] T5 · S6 · `CambioCore/Split` + tests · commit `724a669`
- [x] T6 · S7 · `CambioCore/CambioStore` + `CambioCopy` + tests · commit `c9e1b36`
- [x] T7 · S8 · `CambioApp/Views`: tema, shell, cabecera, keypad, montos rápidos · commit `af76072`
- [x] T8 · S8,S5 · panel de resultado (simple y dividido) + filas de `SplitBill` · commit `af76072`
- [x] T9 · S1 · `CambioApp.xcodeproj` + `Cambio.swift` + README · commit `build(xcode)`
- [x] T10 · verificación: `swift test` (65 tests) + type-check de vistas en modo Swift 5 y 6 + `plutil` del pbxproj

## Log

- **L1** «quiero hacer una app para mi iphone con swift que sea uan iterfax como la app-cambio»
- **L2** Decisión de alcance: paridad completa (elegida por el humano con la vista previa de 6 puntos).
- **L3** Entorno: `xcodebuild` no disponible (developer dir = Command Line Tools), sin `/Applications/Xcode.app`, sin simuladores. `swift 6.4.2` con SDK macOS sí. Consecuencia: la lógica y las vistas se verifican compilando y testeando contra macOS; el binario iOS y el simulador requieren instalar Xcode.
- **L4** Contrato de referencia extraído de `app-cambio/src` con evidencia `path:line` (explorador), incluidas las parejas de aserción de los tests originales.
- **L5** Desvío declarado: la app nativa no muestra el indicador de conexión (`Sin conexión` / `Offline listo`) porque no depende de red; el resto de la línea de estado se conserva.
- **L6** Cambio de arquitectura por el entorno: XCTest no existe en las CLT, así que los tests usan **swift-testing** (requiere `-plugin-path` a `host/plugins/testing` cuando no hay Xcode). Además `libSwiftUIMacros.dylib` no está en las CLT, así que SwiftUI no compila acá: la UI se movió de `CambioKit` a `CambioApp/Views` y el paquete quedó como dominio puro, para que `swift test` no arrastre SwiftUI.
- **L7** Verificación efectiva: `swift test` → **65 tests en 6 suites, todos en verde**; type-check de las nueve vistas con los wrappers sustituidos en modo Swift 5 **y** Swift 6, sin errores ni warnings; `plutil` valida el `project.pbxproj`. Esa verificación encontró y corrigió un bug real: un argumento por defecto `CambioStore()` evaluado en contexto no aislado.
- **L8** Residual honesto: el build iOS, el simulador y el pase a un iPhone no se pueden ejecutar sin Xcode, así que el proyecto Xcode queda sin probar por compilación. Todo lo demás (dominio, redacción, aislamiento de las vistas) está verificado.
