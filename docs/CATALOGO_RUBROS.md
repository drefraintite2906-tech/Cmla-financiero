# Catálogo inicial de rubros — CMLA

**Estado:** DISEÑADO. Cargado en `supabase/migrations/0002_catalogos_iniciales.sql`. Todos los rubros son editables por el administrador; los marcados como "sistema" no se pueden borrar porque los usa el motor financiero.

## 1. Rubros de ingreso (provienen de la producción)

| Código | Rubro | Área |
|---|---|---|
| I-MG | Medicina general | Médica |
| I-ESP | Especialidades | Médica |
| I-ODO | Odontología | Odontológica |
| I-ORTO | Ortodoncia | Odontológica |
| I-LAB | Laboratorio | Diagnóstica |
| I-US | Ultrasonido | Diagnóstica |
| I-ECG | Electrocardiograma | Diagnóstica |
| I-PROC | Procedimientos | Médica |
| I-CIR | Cirugía menor | Médica |
| I-INY | Inyectables | Médica |
| I-CERT | Certificados | Médica |
| I-PSI | Psicología | Salud mental |
| I-PSIQ | Psiquiatría | Salud mental |
| I-ORT | Ortopedia | Médica |
| I-SO | Salud ocupacional | Ocupacional |
| I-OTR | Otros servicios | Otra |

## 2. Otros ingresos (no provienen de la producción)

| Código | Rubro |
|---|---|
| I-ALQ | Alquiler de consultorios |
| I-INT | Intereses bancarios |
| I-OTRO | Otros ingresos no operativos |

## 3. Rubros de egreso y su clasificación

La clase decide **dónde** aparece el egreso en los resultados. Es lo que evita mezclar gastos con inversiones o con retiros.

| Código | Rubro | Clase | ¿Va al estado de resultados? |
|---|---|---|---|
| E-LABEXT | Laboratorio externo | Costo directo | Sí |
| E-INSMED | Insumos médicos | Costo directo | Sí |
| E-MATODO | Material odontológico | Costo directo | Sí |
| E-MEDIC | Medicamentos | Costo directo | Sí |
| E-HON-MED | Honorarios médicos (no originados en producción) | Honorario | Sí |
| E-HON-ODO | Honorarios odontológicos (no originados en producción) | Honorario | Sí |
| E-HON-ESP | Honorarios especialistas (no originados en producción) | Honorario | Sí |
| E-PLAN | Planilla | Gasto operativo | Sí |
| E-CSS | CSS (cuota patronal) | Gasto operativo | Sí |
| E-PREST | Prestaciones laborales | Gasto operativo | Sí |
| E-ALQ | Alquiler | Gasto operativo | Sí |
| E-ELEC | Electricidad | Gasto operativo | Sí |
| E-AGUA | Agua | Gasto operativo | Sí |
| E-INET | Internet y telefonía | Gasto operativo | Sí |
| E-MANT | Mantenimiento | Gasto operativo | Sí |
| E-LIMP | Limpieza | Gasto operativo | Sí |
| E-PUBL | Publicidad | Gasto operativo | Sí |
| E-TEC | Tecnología y software | Gasto operativo | Sí |
| E-PAPEL | Papelería | Gasto operativo | Sí |
| E-IMP-OP | Impuestos y tasas operativas | Gasto operativo | Sí |
| E-OTROS | Otros gastos | Gasto operativo | Sí |
| E-BANC | Gastos y comisiones bancarias | Gasto financiero | Sí (debajo del resultado operativo) |
| E-INTERES | Intereses de préstamos | Gasto financiero | Sí (debajo del resultado operativo) |
| E-IMP-RTA | Impuesto sobre la renta | Impuesto | Sí (debajo del resultado operativo) |
| E-EQUIPO | Equipos médicos | Inversión | **No**, solo flujo de caja |
| E-INVERS | Otras inversiones | Inversión | **No**, solo flujo de caja |
| E-CAPITAL | Obligaciones financieras (abono a capital) | Financiamiento | **No**, solo flujo de caja |
| E-RETIRO | Retiros de propietarios | Patrimonial | **No**, solo flujo de caja |

### Notas importantes

- **Honorarios de la producción no se registran como egreso.** Los honorarios que nacen de cada servicio (por ejemplo, el 50% de odontología) ya se calculan en la producción. Registrarlos además como egreso los descontaría dos veces. Los rubros E-HON-* son solo para honorarios que **no** salen de un servicio registrado, por ejemplo un turno pagado por hora o un reemplazo.
- **Préstamos:** cada cuota se divide en intereses (E-INTERES, es gasto) y abono a capital (E-CAPITAL, no es gasto).
- **Comisiones de tarjeta y Yappy** se registran automáticamente al cobrar (cobro bruto − comisión = depósito neto) y se reportan en E-BANC.

## 4. Especialidades / áreas iniciales

Medicina general, Especialidades, Odontología, Ortodoncia, Laboratorio, Ultrasonido, Electrocardiograma, Procedimientos, Cirugía menor, Inyectables, Certificados, Psicología, Psiquiatría, Ortopedia, Salud ocupacional, Otros.

## 5. Cuentas de dinero previstas

Caja efectivo, Yappy, Banco, ACH, Tarjetas. Los nombres de banco, números de cuenta y porcentajes de comisión se cargan en la implementación con los datos reales que entregue la clínica.

## 6. Lo que NO se carga sin datos reales

Servicios específicos con tarifa, profesionales, porcentajes individuales, pagadores (empresas y aseguradoras) y saldos iniciales. El sistema no inventa estos datos; se cargan con la información de la clínica.
