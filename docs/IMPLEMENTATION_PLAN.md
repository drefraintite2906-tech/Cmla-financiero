# Plan técnico de implementación — CMLA

**Estado de la Fase 1:** documentación y esquema DISEÑADOS; esquema VALIDADO en base local desechable. **Aprobada por el Dr. Efraín el 14-dic-2026.**

Cada fase termina con un informe que distingue **diseñado / implementado / probado / desplegado**, y con archivos creados, pruebas y resultados, errores, pendientes y siguiente fase. No se avanza con errores críticos abiertos.

## Fases

| Fase | Contenido | Entregable verificable | Depende de |
|---|---|---|---|
| **1. Arquitectura y base de datos** | Estos documentos, esquema SQL, catálogos, pruebas de reglas | Documentos + SQL que pasa 36/36 pruebas en local | — |
| **2. Usuarios y permisos** | Repositorio Next.js, proyecto Supabase de **pruebas**, login, roles, menú por rol, pantalla de usuarios | Los 4 roles entran y ven solo lo suyo; pruebas Playwright de permisos | Revisión Fase 1; acceso a Supabase y GitHub |
| **3. Ingresos y egresos** | Registro de atenciones, servicios, cobros (parciales), otros ingresos, egresos, catálogos de servicios y tarifas | Producción no cobrada, cobro parcial y total, egreso, sin duplicados | Fase 2; lista real de servicios y tarifas |
| **4. Producción individual** | Ficha del profesional, reportes de producción diaria/semanal/mensual/anual | Suma por profesional = total | Fase 3 |
| **5. Profesionales y honorarios** | Reglas de participación con vigencia, liquidaciones, pago de honorarios, rentabilidad | Participaciones = liquidaciones; pago parcial de honorarios | Fase 4; porcentajes reales por profesional |
| **6. Caja y bancos** | Cuentas, turnos, cierre diario, transferencias, comisiones, conciliación | Cierre cuadra; diferencias con nota; transferencias neutras | Fase 3; cuentas y comisiones reales |
| **7. Motor financiero** | Funciones puras A–L, vistas de resultados, cierre mensual | 100% de fórmulas con prueba unitaria; mes cerrado inmodificable | Fases 3–6 |
| **8. Dashboard y gráficas** | KPI, 10 gráficas, filtros, ficha individual | Cifras del Dashboard = reportes = base de datos | Fase 7 |
| **9. Reportes** | 13 reportes PDF y Excel | Totales de cada reporte cuadran con el Dashboard | Fase 7 |
| **10. Pruebas, seguridad y despliegue** | Pruebas E2E completas, revisión de seguridad, proyecto Supabase de **producción**, Vercel, respaldo, manual y capacitación | Checklist de salida firmado; restauración de respaldo probada | Todo lo anterior; autorización para producción |

## Prioridad del módulo de producción profesional

Como es obligatorio y prioritario, las Fases 3, 4 y 5 se pueden presentar juntas como un primer entregable utilizable: **registrar producción → ver producción por profesional → calcular honorarios**. Así la clínica empieza a capturar datos reales antes de tener caja, bancos y Dashboard.

## Lo que necesito de la clínica para avanzar

Para la Fase 2:
1. **Dónde se aloja.** Propuesta: cuenta de Supabase (plan gratuito para pruebas; plan Pro, alrededor de 25 USD/mes, para producción por las copias diarias) y Vercel para la aplicación. Confirmar precios vigentes al contratar.
2. **Repositorio en GitHub.** Puedo crear uno privado en su cuenta de GitHub, que ya está vinculada.
3. Nombres y correos de los primeros usuarios por rol (pueden ser de prueba al inicio).

Para las Fases 3 a 6:
4. Lista de servicios con tarifa (particular y, si aplica, empresa / aseguradora).
5. Profesionales activos con su modalidad y porcentajes.
6. Empresas y aseguradoras con días de crédito.
7. Cuentas bancarias, Yappy y tarjetas, con su % de comisión.
8. Fecha de arranque y saldos iniciales de caja y bancos ese día.

## Decisiones (confirmadas por el Dr. Efraín el 14-dic-2026)

| # | Decisión | Queda así |
|---|---|---|
| 1 | Base para pagar honorarios | Al **cobrarse** el servicio (configurable por profesional si luego hace falta) |
| 2 | Margen operativo | Sobre la **producción neta** |
| 3 | Quién mantiene servicios y tarifas | **Administración** (y el admin. del sistema) |
| 4 | Formato de moneda | Dólares: `$12,345.67` |
| 5 | Facturación electrónica | Fuera de alcance; se guarda el número fiscal |
| 6 | Color institucional | `#0D448F`, tomado del logo |

## Cronograma orientativo

Depende de la disponibilidad de datos y de las revisiones. Si cada revisión toma pocos días, una estimación razonable es de 8 a 12 semanas hasta producción, con un primer uso real (producción + honorarios) hacia la semana 4 o 5. Es una estimación, no un compromiso.
