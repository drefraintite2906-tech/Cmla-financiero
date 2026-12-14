# Plan de pruebas — CMLA

## 1. Niveles

| Nivel | Herramienta | Qué prueba | Cuándo |
|---|---|---|---|
| Reglas de base de datos | SQL (script actual; pgTAP en el repositorio) | Restricciones, triggers, RLS, vistas | Cada migración |
| Unitarias | Vitest | Fórmulas del motor financiero, redondeo, validaciones Zod | Cada cambio |
| Integración | Vitest + Supabase local | Servicios contra la BD real local | Cada fase |
| Extremo a extremo | Playwright | Flujos completos por rol en navegador (escritorio y móvil) | Fin de cada fase |
| Conciliación de cifras | Script | Dashboard = reportes = base de datos | Fases 8–10 |

## 2. Resultado de la Fase 1 (pruebas ejecutadas)

Base: PostgreSQL 16 local y desechable, con datos **ficticios**. Script: `scripts/validar_db.sh`. Resultado: **36 de 36 verificaciones pasaron.**

| # | Verificación | Resultado |
|---|---|---|
| 1 | Odontología: bruto 45 − desc. 5 = neto 40; 50% = 20 profesional, 20 clínica; costo directo 3.50 | ✓ |
| 2 | Producción no cobrada aparece como pendiente | ✓ |
| 3 | Producción no cobrada no genera movimiento de dinero | ✓ |
| 4 | Ortodoncia 30% de 33.33 = 10.00; clínica 23.33; suma exacta | ✓ |
| 5 | Servicio anterior conserva la regla vigente cuando se realizó | ✓ |
| 6 | Servicio nuevo usa la regla nueva | ✓ |
| 7 | Dos reglas del mismo alcance no se solapan | ✓ rechazado |
| 8 | Regla individual del profesional prevalece sobre la de la especialidad | ✓ |
| 9 | Cobro parcial: cobrado 15, pendiente 25 | ✓ |
| 10 | Cuentas por cobrar reflejan el saldo | ✓ |
| 11 | Un cobro no excede el saldo pendiente | ✓ rechazado |
| 12 | Cobro completo: estado cobrado | ✓ |
| 13 | Tarjeta: bruto 25.00 − comisión 0.75 = neto 24.25 | ✓ |
| 14 | Misma transacción electrónica no se registra dos veces | ✓ rechazado |
| 15 | Un cobro no entra dos veces al libro | ✓ rechazado |
| 16 | El libro de movimientos no se edita | ✓ rechazado |
| 17 | Transferencia sin registro de transferencia | ✓ rechazado |
| 18 | Transferencia entre cuentas propias no cambia el total | ✓ |
| 19 | No se borran servicios | ✓ rechazado |
| 20 | No se editan montos de un servicio | ✓ rechazado |
| 21 | Anular exige motivo | ✓ rechazado |
| 22 | Servicio anulado sale de la producción | ✓ |
| 23 | La anulación queda en auditoría | ✓ |
| 24 | Factura de proveedor no se duplica | ✓ rechazado |
| 25 | Nada se registra en un período cerrado | ✓ rechazado |
| 26 | Suma por profesional = total | ✓ |
| 27–33 | Recepción: no ve egresos, porcentajes, saldos ni honorarios; no registra egresos; sí registra producción y ve la producción operativa | ✓ |
| 34–36 | Gerencia: ve egresos y honorarios; no altera registros operativos | ✓ |

**Qué NO se probó todavía:** liquidaciones completas, pago parcial de honorarios, cierres diarios y mensuales de extremo a extremo, conciliaciones, exportaciones, Dashboard y el comportamiento en Supabase real (Auth y Storage). Están en las fases siguientes.

## 3. Pruebas obligatorias por fase

| Prueba obligatoria | Fase | Tipo |
|---|---|---|
| Registro de producción no cobrada | 3 | Integración + E2E |
| Cobro parcial y completo | 3 | Integración + E2E |
| Cálculo de participaciones | 5 | Unitaria + BD |
| Producción por profesional y por especialidad | 4 | Integración |
| Liquidaciones y pago parcial de honorarios | 5 | Integración + E2E |
| Participaciones = liquidaciones | 5 | Conciliación |
| Egresos (clase correcta en resultados) | 3, 7 | Unitaria |
| Conciliaciones | 6 | Integración |
| Cierres diarios | 6 | Integración + E2E |
| Consolidación mensual y bloqueo del mes | 7 | Integración |
| Resultados financieros (A–L) | 7 | Unitaria, 100% de fórmulas |
| Prevención de duplicados | 3, 6 | BD |
| Exportaciones PDF y Excel | 9 | Integración (totales del archivo = BD) |
| Permisos por rol | 2 y cada fase | BD + E2E |
| Auditoría | Cada fase | BD |

## 4. Casos de borde del motor financiero (Vitest, Fase 7)

- Descuento igual al bruto (neto 0).
- Porcentajes con decimales (33.33%) y redondeo de centavos.
- Cobro parcial en un mes y saldo en el siguiente.
- Servicio de un mes y anulación en el mes siguiente (ajuste, no edición).
- Mes sin ingresos (margen = "no aplica", no división por cero).
- Cobro con comisión + transferencia a banco el mismo día.
- Profesional en planilla (honorario 0) sin doble costo.
- Egreso de inversión: afecta caja, no resultado.
- Cuota de préstamo dividida en interés y capital.

## 5. Criterio de salida a producción

- Todas las pruebas en verde.
- Cifras del Dashboard, reportes y BD cuadran en un mes de datos de prueba.
- Revisión de seguridad sin hallazgos críticos.
- Restauración de respaldo probada.
- Autorización del Dr. Efraín.
