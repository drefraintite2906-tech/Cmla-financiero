# Modelo de producción profesional — CMLA

**Estado:** DISEÑADO. Las reglas de cálculo ya funcionan en la base de datos de prueba local; la interfaz no existe todavía.

## 1. Idea central

Cada servicio que realiza un profesional se registra **una sola vez**, en el momento de la atención, **aunque el paciente no haya pagado**. A partir de ese único registro se obtiene todo lo demás: producción, honorario, parte de la clínica, cobrado, pendiente y rentabilidad.

```mermaid
flowchart TD
  A["Atención<br/>(fecha, profesional, paciente, pagador)"] --> B["Servicio realizado<br/>cantidad × tarifa − descuento"]
  B --> C{"Regla de participación<br/>vigente ese día"}
  C --> D["Honorario del profesional<br/>(congelado)"]
  C --> E["Parte de la clínica<br/>(congelada)"]
  B --> F["Costo directo del servicio<br/>(congelado)"]
  B --> G["Cobros aplicados<br/>(0, parcial o total)"]
  G --> H["Pendiente = neto − cobrado"]
  D --> I["Liquidación de honorarios"]
```

## 2. Ficha del profesional

| Campo | Ejemplo de valores |
|---|---|
| Nombre completo, cédula, registro / idoneidad | — |
| Especialidad principal | Odontología |
| Tipo de profesional | Médico general, especialista, odontólogo, ortodoncista, psicólogo, tecnólogo, otro |
| Modalidad de contratación | Planilla, servicios profesionales, alquiler de consultorio, mixto |
| Estado | Activo / inactivo |
| Fecha de incorporación y de salida | — |
| Reglas de participación | Historial con vigencia (ver §3) |

## 3. Reglas de participación

### Modalidades

| Modalidad | Cómo se calcula el honorario | Ejemplo |
|---|---|---|
| Porcentaje | neto × % profesional | Odontología: 50% profesional, 50% clínica |
| Tarifa fija | monto fijo por servicio (nunca mayor que el neto) | Lectura de ultrasonido: B/. X por estudio |
| Por procedimiento | monto fijo × cantidad | Inyectables: B/. X por aplicación |
| Salario | 0 por servicio (se paga por planilla) | Médico general en planilla |
| Especial | monto indicado por administración, con motivo | Acuerdos puntuales |

La parte de la clínica se calcula **por diferencia** (neto − honorario), así la suma siempre cuadra al centavo.

### Alcance y prioridad

Una regla puede aplicarse a un profesional, a una especialidad, a un servicio o a combinaciones. Gana la más específica:

1. Profesional + servicio
2. Profesional + especialidad
3. Profesional
4. Servicio
5. Especialidad

Configuración inicial aprobada: **Odontología 50% clínica / 50% profesional; Ortodoncia 70% clínica / 30% profesional.** Ambas editables.

### Vigencia e historia

- Cambiar un porcentaje **no edita** la regla: se cierra la anterior con fecha fin y se crea una nueva con fecha de inicio y motivo.
- Cada servicio guarda la regla que estaba vigente el día de la atención. Un cambio de hoy no modifica la producción de ayer (verificado en la prueba 3).
- La base de datos impide dos reglas del mismo alcance con fechas superpuestas.

## 4. Estados de cada servicio

| Dimensión | Estados | Cómo se obtiene |
|---|---|---|
| Registro | Activo / anulado | Campo `status` (anular exige motivo) |
| Facturación | No facturado / facturado | Existe línea de factura vigente |
| Cobro | Pendiente / parcial / cobrado | Suma de cobros aplicados contra el neto |
| Honorario | Generado / en liquidación / pagado | Liquidaciones y pagos |

## 5. Indicadores por profesional

Para cualquier rango de fechas (día, semana, mes, año) y con filtros por especialidad y servicio:

| Indicador | Cálculo |
|---|---|
| Producción bruta | Σ cantidad × tarifa |
| Descuentos | Σ descuentos |
| Producción neta | bruta − descuentos |
| Pacientes atendidos | pacientes distintos con al menos un servicio |
| Procedimientos | Σ cantidad |
| Producción promedio por paciente | neta ÷ pacientes atendidos |
| Producción facturada / cobrada / pendiente | según estados del §4 |
| Honorarios generados | Σ honorario congelado |
| Honorarios pagados / pendientes | según liquidaciones y pagos |
| Ingreso para la clínica | Σ parte de la clínica |
| Costos directos atribuibles | Σ costo directo congelado + egresos asignados al profesional |
| Margen de contribución | ingreso clínica − costos directos |
| Margen de contribución % | margen ÷ producción neta |
| Comparación | mismo período anterior y mismo mes del año anterior |

## 6. Ficha de rentabilidad individual

```
Producción bruta                         B/.  X
(−) Descuentos                           B/.  X
= Producción neta                        B/.  X
(−) Participación profesional            B/.  X
= Ingreso de la clínica                  B/.  X
(−) Costos directos atribuibles          B/.  X
= Margen de contribución                 B/.  X    (  % de la producción neta)
```

El ranking del Dashboard ordena por **margen de contribución**, no solo por producción. Un profesional con mucha producción pero alto costo de material puede aportar menos que otro con menor producción.

## 7. Liquidación de honorarios

1. Administración elige profesional y período.
2. El sistema propone los servicios (o cobros) no liquidados todavía.
3. Se pueden agregar ajustes con nota obligatoria.
4. Se aprueba y queda como cuenta por pagar.
5. Los pagos (totales o parciales) salen de una cuenta y quedan en el libro.
6. Un servicio o cobro no puede entrar en dos liquidaciones (la base de datos lo impide).

**Base de liquidación — confirmada (14-dic-2026):** el honorario se paga cuando el paciente **paga** el servicio. El diseño permite cambiarlo por regla si algún profesional lo necesita.

## 8. Verificaciones obligatorias del módulo

- La suma de la producción por profesional coincide con la producción total (prueba 9 ✓).
- Los cobros parciales calculan bien el pendiente (prueba 5 ✓).
- Las participaciones coinciden con las liquidaciones (se probará en la Fase 5).
- Un servicio pendiente no aparece como dinero recibido (prueba 1 ✓).
