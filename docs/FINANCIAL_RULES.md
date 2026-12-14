# Reglas financieras — CMLA

**Estado:** DISEÑADO. Estas fórmulas se implementarán como funciones puras en `src/domain/finance` con pruebas unitarias (Vitest) en la Fase 7. Las reglas de integridad ya están en la base de datos de prueba.

## 1. Las tres miradas que nunca se mezclan

| Mirada | Pregunta que responde | Fecha que manda |
|---|---|---|
| **Producción** | ¿Cuánto trabajo se hizo? | Fecha de atención |
| **Resultado (devengado)** | ¿Ganamos o perdimos? | Fecha de atención / fecha de la factura del proveedor |
| **Flujo de caja** | ¿Cuánto dinero entró y salió? | Fecha de cobro / fecha de pago |

Ejemplo: un servicio de B/. 100 realizado el 28 de enero y cobrado el 5 de febrero es producción y resultado de **enero**, pero dinero de **febrero**.

## 2. Definiciones (A–L)

| | Concepto | Definición |
|---|---|---|
| A | Producción | Σ neto de servicios activos (cantidad × tarifa − descuento) |
| B | Facturación | Σ líneas de factura vigentes |
| C | Cobros | Σ cobros brutos recibidos (pagos activos) |
| D | Ingresos reconocidos | Producción neta **total** del período (incluye la parte del profesional) + otros ingresos devengados |
| E | Costos directos | Costos directos congelados en los servicios + egresos de clase "costo directo" |
| F | Honorarios devengados | Σ honorarios congelados en los servicios + egresos de clase "honorario" |
| G | Honorarios pagados | Σ pagos a liquidaciones |
| H | Gastos operativos | Egresos de clase "gasto operativo" |
| I | Resultado operativo | D − E − F − H |
| J | Resultado neto | I − gastos financieros − impuesto sobre la renta + otros ingresos no operativos |
| K | Flujo de caja | Entradas de dinero − salidas de dinero (libro), sin transferencias internas |
| L | Cuentas por cobrar / pagar | Neto − cobrado (servicios); devengado − pagado (proveedores y honorarios) |

## 3. Fórmulas

```
PRODUCCIÓN BRUTA         = Σ (cantidad × tarifa)
PRODUCCIÓN NETA          = PRODUCCIÓN BRUTA − DESCUENTOS
HONORARIO (porcentaje)   = redondeo( PRODUCCIÓN NETA × % profesional , 2 )
INGRESO CLÍNICA          = PRODUCCIÓN NETA − HONORARIO               (por diferencia)
MARGEN DE CONTRIBUCIÓN   = INGRESO CLÍNICA − COSTOS DIRECTOS ATRIBUIBLES

INGRESOS RECONOCIDOS     = PRODUCCIÓN NETA + OTROS INGRESOS OPERATIVOS
RESULTADO OPERATIVO      = INGRESOS RECONOCIDOS − COSTOS DIRECTOS − HONORARIOS DEVENGADOS − GASTOS OPERATIVOS
MARGEN OPERATIVO (%)     = RESULTADO OPERATIVO ÷ INGRESOS RECONOCIDOS × 100      (si ingresos = 0 → "no aplica")
RESULTADO NETO           = RESULTADO OPERATIVO − GASTOS FINANCIEROS − IMPUESTO S/RENTA + INGRESOS NO OPERATIVOS

FLUJO DE CAJA            = COBROS EFECTIVOS − PAGOS EFECTIVOS
                           (cobros netos de comisión; incluye inversiones, abonos a capital y retiros;
                            excluye transferencias entre cuentas propias)
```

### Aclaración importante sobre la fórmula de resultado operativo

La especificación define `INGRESO CLÍNICA = PRODUCCIÓN NETA − PARTICIPACIÓN PROFESIONAL` y también `RESULTADO OPERATIVO = INGRESOS RECONOCIDOS − … − HONORARIOS DEVENGADOS − …`.

Si "ingresos reconocidos" fuera el ingreso de la clínica (ya sin honorarios) y luego se restaran otra vez los honorarios devengados, **los honorarios se descontarían dos veces**. Para cumplir la regla "no descontar dos veces honorarios", este diseño define:

> **Ingresos reconocidos = producción neta total** (lo que paga el paciente, incluida la parte del profesional). Los honorarios se restan **una sola vez**, en la línea de honorarios devengados.

Las dos formas de mirarlo dan el mismo número:

```
Producción neta                 1,000
(−) Honorarios devengados        −400
= Ingreso de la clínica           600
(−) Costos directos               −50
(−) Gastos operativos            −300
= Resultado operativo             250     margen operativo = 250 / 1,000 = 25 %
```

**Confirmado (14-dic-2026):** el margen operativo se calcula sobre la producción neta (25% en el ejemplo).

## 4. Reglas que el sistema hace cumplir

| # | Regla | Cómo se garantiza |
|---|---|---|
| 1 | No inventar datos financieros | Sin cifras simuladas en producción; datos ficticios solo en ambientes de prueba |
| 2 | No borrar movimientos históricos | Trigger que bloquea `DELETE` en todas las tablas ✓ |
| 3 | No permitir modificaciones silenciosas | Auditoría con antes/después y usuario ✓; montos de servicios no editables ✓ |
| 4 | No duplicar ingresos ni egresos | Comprobante único, referencia electrónica única, factura de proveedor única, un movimiento de libro por origen ✓ |
| 5 | No mezclar flujo de caja con utilidad | Resultado por fecha de atención; caja por fecha de cobro; vistas separadas |
| 6 | No descontar dos veces los honorarios | Honorarios de producción solo en el servicio; los rubros E-HON-* son solo para honorarios ajenos a la producción; el pago de una liquidación salda una cuenta por pagar, no es un gasto nuevo |
| 7 | Recepción sin acceso a información restringida | RLS + función `produccion_operativa()` ✓ |
| 8 | Auditoría de todo | Trigger en todas las tablas ✓ |
| 9 | Pruebas de fórmulas | Vitest en Fase 7 + pruebas SQL ✓ |
| 10 | Documentar todo | Estos documentos, actualizados por fase |
| 11 | Un cobro no excede lo pendiente | Trigger ✓ |
| 12 | Período cerrado no cambia | Trigger por fecha ✓; los ajustes van al mes abierto |
| 13 | Transferencias propias no son ingreso ni gasto | Tipo de movimiento propio con salida + entrada ✓ |

✓ = verificado con las pruebas de la base local.

## 5. Tratamientos específicos

| Situación | Tratamiento |
|---|---|
| Cobro con tarjeta o Yappy | Se registra cobro bruto, comisión (gasto bancario) y depósito neto |
| Cobro parcial | Se aplica al servicio; el saldo queda en cuentas por cobrar |
| Un pago para varios servicios (empresa que paga varias atenciones de salud ocupacional) | Un pago, varias aplicaciones |
| Anticipo sin servicio todavía | Se registra como pago sin aplicar y queda como saldo a favor del pagador |
| Anulación de un cobro | Se anula con motivo y se crea un movimiento de reverso en el libro |
| Error en un servicio de un mes cerrado | No se toca el mes cerrado; ajuste en el mes abierto, con referencia |
| Compra de equipo médico | Sale de caja (flujo), no reduce el resultado del mes (inversión) |
| Cuota de préstamo | Intereses = gasto financiero; capital = financiamiento (solo flujo) |
| Retiro de los propietarios | Solo flujo de caja; no es gasto |
| Profesional en planilla | Modalidad "salario": honorario por servicio = 0; su costo está en Planilla |
| Diferencia de caja | Se registra como ajuste de cierre con nota obligatoria |

## 6. Redondeo y precisión

- Todos los cálculos en centavos enteros en TypeScript y `NUMERIC` en PostgreSQL. Nunca `float`.
- Redondeo a 2 decimales, mitad hacia arriba, solo al calcular el honorario. La parte de la clínica es la diferencia exacta.
- Totales = suma de valores ya redondeados (así cuadran con los reportes línea por línea).

## 7. Cierres

**Cierre de turno / diario (por cuenta):** saldo esperado = apertura + entradas − salidas del libro. Se cuenta el efectivo o se revisa el reporte del banco. Diferencia = contado − esperado. Si hay diferencia, nota obligatoria y revisión de administración.

**Cierre mensual:**
1. Todos los cierres diarios revisados.
2. Conciliación bancaria del mes.
3. Liquidaciones del mes aprobadas.
4. El sistema calcula y **congela** el consolidado (producción, resultado, flujo, cuentas por cobrar y pagar) en `monthly_closings`.
5. El mes pasa a "cerrado".
