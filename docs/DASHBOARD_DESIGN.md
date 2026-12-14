# Diseño visual del Dashboard — CMLA

**Estado:** DISEÑADO (especificación). Se construye en la Fase 8 con datos reales de la base de datos.

## 1. Principios

Estilo SaaS minimalista: fondo blanco, paneles gris muy claro, azul institucional como color principal, mucho espacio, bordes discretos, gráficas planas. Sin 3D, sin degradados llamativos, sin sombras pesadas, sin gráficas circulares innecesarias.

Regla de oro: **una pregunta por gráfica.** Si una gráfica no responde una pregunta gerencial clara, no va.

## 2. Paleta y tipografía

| Uso | Color | Nota |
|---|---|---|
| Azul institucional (principal) | `#0D448F` | Tomado del logo de CMLA (14-dic-2026). Es un JPG, así que el tono es aproximado; si existe el manual de marca, manda ese código |
| Azul claro (series secundarias, fondos de selección) | `#E7EEF8` | |
| Fondo | `#FFFFFF` | |
| Paneles | `#F7F8FA` | |
| Bordes | `#E5E7EB` | |
| Texto principal / secundario | `#111827` / `#6B7280` | |
| Positivo | `#15803D` | Solo para resultados, nunca decorativo |
| Negativo / alerta | `#B91C1C` | Solo para pérdidas y alertas |

Tipografías de la identidad CMLA: **Montserrat** (títulos y cifras KPI), **Poppins** (subtítulos), **Open Sans** (tablas y texto). Cifras con números tabulares para que alineen.

Formato monetario: `$12,345.67` (confirmado el 14-dic-2026), con miles separados por coma. Porcentajes con un decimal.

## 3. Estructura de la pantalla (escritorio)

```
┌───────────────────────────────────────────────────────────────────────────────┐
│ CMLA ▸ Dashboard            [Este mes ▾] [Profesional ▾] [Especialidad ▾] [Servicio ▾]  │
├───────────────────────────────────────────────────────────────────────────────┤
│  PRODUCCIÓN      INGRESO CLÍNICA    RESULTADO OPERATIVO   FLUJO DE CAJA   POR COBRAR  │
│  $48,200      $29,100         $9,850  ▲ 12%      $6,400       $7,300   │
│  ▲ 8% vs mes ant.  60% de prod.     Margen 20.4%          Cobros − pagos   23 cuentas  │
├───────────────────────────────────────────────┬───────────────────────────────┤
│ Ingresos vs egresos (12 meses)  — líneas      │ Producción por especialidad    │
│                                               │ — barras horizontales          │
├───────────────────────────────────────────────┼───────────────────────────────┤
│ Ranking de profesionales (tabla)              │ Distribución de gastos         │
│ Producción · Ingreso clínica · Margen contr.  │ — barras horizontales          │
├───────────────────────────────────────────────┴───────────────────────────────┤
│ Flujo de caja diario del mes — área discreta + saldo acumulado                │
└───────────────────────────────────────────────────────────────────────────────┘
```

Las cifras del ejemplo son ilustrativas del formato, no datos de la clínica.

- **Fila de KPI: 5 tarjetas como máximo** en la vista principal. El resto de indicadores (costos directos, honorarios, resultado neto, egresos) en la pestaña "Resultados".
- Cada tarjeta: etiqueta, cifra grande, comparación con el período anterior. Verde o rojo solo en la flecha de variación, según si es bueno o malo (más gasto = rojo).
- Tablet: 2 columnas. Android: 1 columna, KPI en carrusel horizontal, filtros en un panel inferior.

## 4. Gráficas

| # | Gráfica | Tipo | Pregunta que responde |
|---|---|---|---|
| 1 | Evolución de ingresos y egresos | Líneas (2 series) | ¿Los ingresos crecen más rápido que los gastos? |
| 2 | Producción por especialidad | Barras horizontales ordenadas | ¿Qué áreas producen más? |
| 3 | Producción por profesional | Barras horizontales ordenadas | ¿Quién produce más? |
| 4 | Rentabilidad por profesional | Tabla de clasificación con barra de margen | ¿Quién aporta más a la clínica, no solo quién produce más? |
| 5 | Distribución de gastos | Barras horizontales por rubro | ¿En qué se va el dinero? |
| 6 | Producción diaria | Columnas del mes con línea de promedio | ¿Qué días son fuertes o flojos? |
| 7 | Comparación mensual | Barras agrupadas: mes actual vs mismo mes año anterior | ¿Vamos mejor que el año pasado? |
| 8 | Evolución de utilidad | Línea con área suave; verde ≥ 0, rojo < 0 | ¿Cuándo ganamos y cuándo perdimos? |
| 9 | Flujo de caja | Área discreta de saldo acumulado + barras de entradas/salidas | ¿Tendremos dinero para pagar? |
| 10 | Participación de cada servicio | Barras horizontales 100% (no circular) | ¿Qué servicios pesan más en la producción? |

Todas con:
- Filtros por fecha, profesional, servicio y especialidad (barra superior, aplican a toda la página).
- Tooltip limpio: fecha, serie, monto USD y variación.
- Animación de entrada de 300 ms, sin rebotes.
- Estado vacío claro ("Sin datos para este filtro") en lugar de una gráfica en cero.
- Botón para exportar los datos de la gráfica a Excel.

## 5. Pantallas por rol

| Rol | Qué ve al entrar |
|---|---|
| Recepción | No ve el Dashboard financiero. Su inicio es "Registro del día": atenciones, cobros, turno de caja |
| Administración | Dashboard completo + pendientes (cierres sin revisar, cuentas por pagar que vencen) |
| Gerencia | Dashboard completo en solo lectura + exportar |
| Profesional (opcional, futuro) | Solo su propia ficha de producción y honorarios |

## 6. Ficha individual del profesional

- Cabecera: nombre, especialidad, modalidad y % vigente.
- KPI: producción neta, pacientes, promedio por paciente, honorarios generados, honorarios pendientes, margen de contribución.
- Gráfica de producción mensual de 12 meses (líneas) con el año anterior en gris.
- Cascada de rentabilidad (producción bruta → margen de contribución) como tabla de 7 líneas, más legible que una gráfica de cascada.
- Tabla de servicios realizados con estado de cobro.
