# Seguridad, privacidad y matriz de permisos — CMLA

**Estado:** DISEÑADO. Las políticas RLS están escritas y probadas en la base local (recepción y gerencia). La autenticación y la interfaz se implementan en la Fase 2.

## 1. Matriz de permisos

✅ = puede · 👁 = solo lectura · ➖ = sin acceso · 📅 = solo lo propio del día

| Función | Recepción | Administración | Gerencia | Admin. sistema |
|---|:---:|:---:|:---:|:---:|
| Registrar atención y servicios | ✅ | ✅ | ➖ | ➖ |
| Ver producción (sin honorarios) | ✅ (últimos 30 días) | ✅ | 👁 | ➖ |
| Ver honorarios y % de participación | ➖ | ✅ | 👁 | ➖ |
| Anular servicios | ➖ (solicita corrección) | ✅ | ➖ | ➖ |
| Registrar cobros y emitir comprobantes | ✅ | ✅ | ➖ | ➖ |
| Ver cobros | 📅 | ✅ | 👁 | ➖ |
| Anular cobros | ➖ (solicita corrección) | ✅ | ➖ | ➖ |
| Emitir / anular facturas | ➖ | ✅ | ➖ | ➖ |
| Abrir y cerrar turno de caja | ✅ | ✅ | ➖ | ➖ |
| Revisar cierre diario | ➖ | ✅ | 👁 | ➖ |
| Registrar egresos | ➖ | ✅ | ➖ | ➖ |
| Ver egresos, bancos y saldos | ➖ | ✅ | 👁 | ➖ |
| Transferencias y conciliaciones | ➖ | ✅ | 👁 | ➖ |
| Gestionar profesionales y participaciones | ➖ | ✅ | 👁 | ➖ |
| Liquidar y pagar honorarios | ➖ | ✅ | 👁 | ➖ |
| Cerrar el mes | ➖ | ✅ | 👁 | ➖ |
| Rentabilidad y Dashboard gerencial | ➖ | ✅ | 👁 | ➖ |
| Exportar reportes PDF / Excel | ➖ (solo comprobantes y su cierre de turno) | ✅ | ✅ | ➖ |
| Solicitar correcciones | ✅ | ✅ | ✅ | ➖ |
| Resolver correcciones | ➖ | ✅ | ➖ | ➖ |
| Ver auditoría | ➖ | ✅ | 👁 | ✅ |
| Gestionar catálogos (servicios, tarifas, rubros, cuentas) | ➖ | ✅ | ➖ | ✅ |
| Aprobar usuarios y asignar roles | ➖ | ➖ | ✅ | ✅ |

**Confirmado (14-dic-2026):** servicios y tarifas los mantienen Administración y el administrador del sistema.

**Decisión del 14-dic-2026:** Gerencia administra el acceso. Toda persona que se registra queda pendiente y sin rol; Gerencia la aprueba y le asigna el rol desde la pantalla *Usuarios y accesos*. Gerencia no puede quitarse su propio rol ni desactivarse. Los roles retirados quedan con fecha (no se borran).

**Decisión del 14-dic-2026 (migración 0005):** mientras la aplicación funciona solo con Gerencia, Gerencia también tiene `honorarios.gestionar` y `catalogos.gestionar` para registrar profesionales y crear centros de producción. Cada profesional queda asignado a uno o varios centros (`professional_centers`); las asignaciones y los profesionales se desactivan, no se borran.

Un usuario puede tener más de un rol (por ejemplo, el Dr. Efraín como Gerencia + Admin. del sistema).

## 2. Cómo se aplica

1. **Supabase Auth** con correo y contraseña; doble factor (TOTP) obligatorio para Administración, Gerencia y Admin. del sistema.
2. **RLS en todas las tablas.** Sin política = sin acceso. Cada política consulta `app.has_permission('codigo')`.
3. **Validación en el servidor** con Zod en cada acción, además de la BD. La interfaz oculta lo que no corresponde, pero la seguridad real está en el servidor y en la BD.
4. **La clave `service_role` nunca sale del servidor** y solo se usa en tareas administrativas puntuales (crear usuarios).
5. **Recepción** ve la producción a través de `produccion_operativa()`, que no incluye honorarios, porcentajes ni costos (probado).
6. **Sesiones:** cierre automático tras 30 minutos de inactividad en equipos compartidos de recepción.

## 3. Auditoría

- Trigger en todas las tablas: guarda tabla, registro, acción, datos antes y después, usuario y hora.
- `audit_logs` es de solo inserción: no se puede editar ni borrar (probado).
- Los `DELETE` están bloqueados en todas las tablas; se anula con motivo (probado).
- Pantalla de auditoría con filtros por usuario, fecha, tabla y registro.

## 4. Protección de datos personales

Base legal: Ley 81 de 2019 de Panamá sobre protección de datos personales y su reglamento (a revisar con el asesor legal de la clínica antes de producción).

- **Minimización:** del paciente solo se guarda expediente, nombre y cédula, lo necesario para cobrar. No se guardan diagnósticos, motivos de consulta ni resultados.
- Los nombres de pacientes no aparecen en el Dashboard ni en reportes gerenciales; solo en comprobantes y cuentas por cobrar.
- Comprobantes adjuntos en un bucket **privado** de Supabase Storage, con enlaces firmados de corta duración.
- Cifrado en tránsito (HTTPS) y en reposo (proporcionado por Supabase).

## 5. Copias de seguridad y continuidad

- Copias diarias automáticas de Supabase en el proyecto de producción. Recomendado activar la recuperación a un punto en el tiempo (PITR) del plan de pago.
- Exportación mensual adicional (respaldo lógico) a un almacenamiento de la clínica, tras cada cierre mensual.
- Prueba de restauración una vez por trimestre en el ambiente de pruebas.

## 6. Ambientes

- Proyectos Supabase separados para pruebas y producción, con claves distintas.
- Datos ficticios solo en pruebas. En producción no se usan cifras simuladas.
- Ninguna migración se ejecuta en producción sin autorización escrita del Dr. Efraín.

## 7. Riesgos identificados

| Riesgo | Mitigación |
|---|---|
| Computador de recepción compartido | Cierre de sesión por inactividad; cada persona con su usuario |
| Un administrador corrige cifras para cuadrar | Auditoría, sin borrados, reversos visibles, gerencia con acceso de lectura a todo |
| Doble registro del mismo cobro electrónico | Referencia única por cuenta (probado) |
| Pérdida de datos | Copias diarias + respaldo mensual + prueba de restauración |
| Fuga de la clave `service_role` | Solo en variables de entorno del servidor; rotación si se sospecha |
