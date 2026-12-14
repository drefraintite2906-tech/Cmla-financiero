"use client";

import { useMemo, useState, useTransition } from "react";
import {
  AREAS,
  CONTRATOS,
  ETIQUETA_AREA,
  ETIQUETA_CONTRATO,
  ETIQUETA_TIPO,
  TIPOS,
  agruparPorCentro,
  centrosDe,
  type Asignacion,
  type Centro,
  type DatosProfesional,
  type Profesional,
} from "@/lib/profesionales";
import { cambiarEstadoCentro, cambiarEstadoProfesional, crearCentro, guardarProfesional, type Resultado } from "./actions";

type Props = {
  centros: Centro[];
  profesionales: Profesional[];
  asignaciones: Asignacion[];
  puedeGestionar: boolean;
  puedeCrearCentros: boolean;
};

type Modo = { tipo: "nada" } | { tipo: "profesional"; editar?: Profesional; centro?: number } | { tipo: "centro" };

const hoy = () => new Date().toLocaleDateString("en-CA", { timeZone: "America/Panama" });

export function PanelProfesionales({ centros, profesionales, asignaciones, puedeGestionar, puedeCrearCentros }: Props) {
  const [modo, setModo] = useState<Modo>({ tipo: "nada" });
  const [busqueda, setBusqueda] = useState("");
  const grupos = useMemo(() => agruparPorCentro(centros, profesionales, asignaciones), [centros, profesionales, asignaciones]);
  const inactivos = profesionales.filter((p) => !p.active);
  const centrosInactivos = centros.filter((c) => !c.active);
  const activos = profesionales.filter((p) => p.active).length;
  const filtro = busqueda.trim().toLowerCase();
  const visibles = filtro
    ? grupos
        .map((g) => ({
          ...g,
          profesionales: g.name.toLowerCase().includes(filtro) ? g.profesionales : g.profesionales.filter((p) => p.full_name.toLowerCase().includes(filtro)),
        }))
        .filter((g) => g.name.toLowerCase().includes(filtro) || g.profesionales.length > 0)
    : grupos;

  const abrirProfesional = (editar?: Profesional, centro?: number) => {
    setModo({ tipo: "profesional", editar, centro });
    window.scrollTo({ top: 0, behavior: "smooth" });
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <p className="text-sm text-gray-600">
          <strong className="text-gray-900">{activos}</strong> profesionales activos en{" "}
          <strong className="text-gray-900">{grupos.length}</strong> centros de producción
        </p>
        <div className="flex flex-wrap gap-2">
          <input
            value={busqueda}
            onChange={(e) => setBusqueda(e.target.value)}
            placeholder="Buscar profesional o centro"
            aria-label="Buscar profesional o centro"
            className="w-56 rounded-lg border border-line bg-white px-3 py-2 text-sm"
          />
          {puedeCrearCentros && (
            <button onClick={() => setModo({ tipo: "centro" })} className="rounded-lg border border-brand px-3 py-2 text-sm font-semibold text-brand hover:bg-brand-light">
              + Nuevo centro
            </button>
          )}
          {puedeGestionar && (
            <button onClick={() => abrirProfesional()} className="rounded-lg bg-brand px-3 py-2 text-sm font-semibold text-white hover:bg-brand-dark">
              + Agregar profesional
            </button>
          )}
        </div>
      </div>

      {modo.tipo === "centro" && <FormularioCentro onCerrar={() => setModo({ tipo: "nada" })} />}
      {modo.tipo === "profesional" && (
        <FormularioProfesional
          key={modo.editar?.id ?? `nuevo-${modo.centro ?? ""}`}
          centros={centros.filter((c) => c.active)}
          editar={modo.editar}
          centrosIniciales={modo.editar ? centrosDe(modo.editar, asignaciones) : modo.centro ? [modo.centro] : []}
          onCerrar={() => setModo({ tipo: "nada" })}
        />
      )}

      <div className="grid gap-4 md:grid-cols-2">
        {visibles.map((g) => (
          <section key={g.id} className="rounded-xl border border-line bg-white">
            <header className="flex items-center justify-between gap-2 border-b border-line px-5 py-3">
              <div>
                <h2 className="font-display text-base font-bold text-gray-900">{g.name}</h2>
                <p className="text-xs text-gray-500">
                  Área {ETIQUETA_AREA[g.area].toLowerCase()} · {g.profesionales.length}{" "}
                  {g.profesionales.length === 1 ? "profesional" : "profesionales"}
                </p>
              </div>
              {puedeGestionar && (
                <button onClick={() => abrirProfesional(undefined, g.id)} className="rounded-lg px-2 py-1 text-xs font-semibold text-brand hover:bg-brand-light">
                  + Agregar aquí
                </button>
              )}
            </header>
            {g.profesionales.length === 0 ? (
              <div className="flex items-center justify-between px-5 py-4 text-sm text-gray-400">
                <span>Sin profesionales asignados.</span>
                {puedeCrearCentros && <BotonEstadoCentro id={g.id} activo />}
              </div>
            ) : (
              <ul className="divide-y divide-line">
                {g.profesionales.map((p) => (
                  <li key={p.id} className="flex items-center justify-between gap-3 px-5 py-3">
                    <div className="min-w-0">
                      <p className="truncate text-sm font-medium text-gray-900">{p.full_name}</p>
                      <p className="text-xs text-gray-500">
                        {ETIQUETA_TIPO[p.professional_type]} · {ETIQUETA_CONTRATO[p.contract_type]}
                        {!p.principal && " · centro adicional"}
                      </p>
                    </div>
                    {puedeGestionar && (
                      <button onClick={() => abrirProfesional(p)} className="shrink-0 rounded-lg border border-line px-2.5 py-1 text-xs text-gray-700 hover:bg-panel">
                        Editar
                      </button>
                    )}
                  </li>
                ))}
              </ul>
            )}
          </section>
        ))}
        {visibles.length === 0 && <p className="text-sm text-gray-500">No hay resultados para “{busqueda}”.</p>}
      </div>

      {(inactivos.length > 0 || centrosInactivos.length > 0) && (
        <details className="rounded-xl border border-line bg-white px-5 py-3">
          <summary className="cursor-pointer text-sm font-semibold text-gray-600">
            Desactivados ({inactivos.length} profesionales, {centrosInactivos.length} centros)
          </summary>
          <ul className="mt-3 divide-y divide-line">
            {inactivos.map((p) => (
              <li key={p.id} className="flex items-center justify-between gap-3 py-2 text-sm">
                <span>
                  {p.full_name} <span className="text-xs text-gray-400">· retirado el {p.left_on ?? "—"}</span>
                </span>
                {puedeGestionar && <BotonEstadoProfesional id={p.id} activo={false} />}
              </li>
            ))}
            {centrosInactivos.map((c) => (
              <li key={`c${c.id}`} className="flex items-center justify-between gap-3 py-2 text-sm">
                <span>
                  Centro: {c.name}
                </span>
                {puedeCrearCentros && <BotonEstadoCentro id={c.id} activo={false} />}
              </li>
            ))}
          </ul>
        </details>
      )}
    </div>
  );
}

function useAccion() {
  const [pendiente, iniciar] = useTransition();
  const [error, setError] = useState<string>();
  const ejecutar = (fn: () => Promise<Resultado>, alTerminar?: () => void) =>
    iniciar(async () => {
      const r = await fn();
      setError(r.error);
      if (!r.error) alTerminar?.();
    });
  return { pendiente, error, ejecutar };
}

function BotonEstadoProfesional({ id, activo, onListo }: { id: string; activo: boolean; onListo?: () => void }) {
  const { pendiente, error, ejecutar } = useAccion();
  return (
    <span className="flex items-center gap-2">
      {error && <span className="text-xs text-red-700">{error}</span>}
      <button
        disabled={pendiente}
        onClick={() => ejecutar(() => cambiarEstadoProfesional(id, !activo), onListo)}
        className={`rounded-lg border px-2.5 py-1 text-xs font-medium disabled:opacity-60 ${activo ? "border-red-200 text-red-700 hover:bg-red-50" : "border-line text-gray-700 hover:bg-panel"}`}
      >
        {activo ? "Retirar profesional" : "Reactivar"}
      </button>
    </span>
  );
}

function BotonEstadoCentro({ id, activo }: { id: number; activo: boolean }) {
  const { pendiente, error, ejecutar } = useAccion();
  return (
    <span className="flex items-center gap-2">
      {error && <span className="text-xs text-red-700">{error}</span>}
      <button
        disabled={pendiente}
        onClick={() => ejecutar(() => cambiarEstadoCentro(id, !activo))}
        className="rounded-lg px-2 py-1 text-xs text-gray-500 hover:bg-panel hover:text-gray-800 disabled:opacity-60"
      >
        {activo ? "Desactivar centro" : "Reactivar"}
      </button>
    </span>
  );
}

const campo = "w-full rounded-lg border border-line bg-white px-3 py-2 text-sm";
const etiqueta = "mb-1 block text-xs font-medium text-gray-600";

function FormularioCentro({ onCerrar }: { onCerrar: () => void }) {
  const [nombre, setNombre] = useState("");
  const [area, setArea] = useState<(typeof AREAS)[number]>("medica");
  const { pendiente, error, ejecutar } = useAccion();
  return (
    <form
      onSubmit={(e) => {
        e.preventDefault();
        ejecutar(() => crearCentro(nombre, area), onCerrar);
      }}
      className="rounded-xl border border-brand/30 bg-brand-light/40 p-5"
    >
      <h2 className="mb-3 font-display text-base font-bold text-gray-900">Nuevo centro de producción</h2>
      <div className="grid gap-3 sm:grid-cols-[2fr_1fr_auto] sm:items-end">
        <label>
          <span className={etiqueta}>Nombre del centro</span>
          <input autoFocus required value={nombre} onChange={(e) => setNombre(e.target.value)} placeholder="Ej.: Cardiología" className={campo} />
        </label>
        <label>
          <span className={etiqueta}>Área</span>
          <select value={area} onChange={(e) => setArea(e.target.value as (typeof AREAS)[number])} className={campo}>
            {AREAS.map((a) => (
              <option key={a} value={a}>{ETIQUETA_AREA[a]}</option>
            ))}
          </select>
        </label>
        <div className="flex gap-2">
          <button type="button" onClick={onCerrar} className="rounded-lg border border-line bg-white px-3 py-2 text-sm text-gray-700">Cancelar</button>
          <button disabled={pendiente} className="rounded-lg bg-brand px-3 py-2 text-sm font-semibold text-white hover:bg-brand-dark disabled:opacity-60">
            {pendiente ? "Guardando…" : "Crear centro"}
          </button>
        </div>
      </div>
      {error && <p role="alert" className="mt-2 text-sm text-red-700">{error}</p>}
    </form>
  );
}

function FormularioProfesional({
  centros,
  editar,
  centrosIniciales,
  onCerrar,
}: {
  centros: Centro[];
  editar?: Profesional;
  centrosIniciales: number[];
  onCerrar: () => void;
}) {
  const [d, setD] = useState<DatosProfesional>({
    id: editar?.id ?? null,
    nombre: editar?.full_name ?? "",
    cedula: editar?.id_document ?? "",
    idoneidad: editar?.license_number ?? "",
    tipo: editar?.professional_type ?? "medico_general",
    contrato: editar?.contract_type ?? "servicios_profesionales",
    ingreso: editar?.joined_on ?? hoy(),
    principal: centrosIniciales[0] ?? 0,
    centros: centrosIniciales.slice(1),
  });
  const { pendiente, error, ejecutar } = useAccion();
  const set = <K extends keyof DatosProfesional>(k: K, v: DatosProfesional[K]) => setD((x) => ({ ...x, [k]: v }));
  const alternarCentro = (id: number) =>
    set("centros", d.centros.includes(id) ? d.centros.filter((c) => c !== id) : [...d.centros, id]);

  return (
    <form
      onSubmit={(e) => {
        e.preventDefault();
        ejecutar(() => guardarProfesional({ ...d, centros: d.centros.filter((c) => c !== d.principal) }), onCerrar);
      }}
      className="rounded-xl border border-brand/30 bg-brand-light/40 p-5"
    >
      <h2 className="mb-3 font-display text-base font-bold text-gray-900">{editar ? `Editar a ${editar.full_name}` : "Agregar profesional"}</h2>
      <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
        <label className="sm:col-span-2 lg:col-span-1">
          <span className={etiqueta}>Nombre completo</span>
          <input autoFocus required value={d.nombre} onChange={(e) => set("nombre", e.target.value)} placeholder="Ej.: Dra. Ana Morales" className={campo} />
        </label>
        <label>
          <span className={etiqueta}>Centro de producción principal</span>
          <select required value={d.principal || ""} onChange={(e) => set("principal", Number(e.target.value))} className={campo}>
            <option value="" disabled>Elija un centro</option>
            {centros.map((c) => (
              <option key={c.id} value={c.id}>{c.name}</option>
            ))}
          </select>
        </label>
        <label>
          <span className={etiqueta}>Tipo de profesional</span>
          <select value={d.tipo} onChange={(e) => set("tipo", e.target.value as DatosProfesional["tipo"])} className={campo}>
            {TIPOS.map((t) => (
              <option key={t} value={t}>{ETIQUETA_TIPO[t]}</option>
            ))}
          </select>
        </label>
        <label>
          <span className={etiqueta}>Modalidad de contrato</span>
          <select value={d.contrato} onChange={(e) => set("contrato", e.target.value as DatosProfesional["contrato"])} className={campo}>
            {CONTRATOS.map((t) => (
              <option key={t} value={t}>{ETIQUETA_CONTRATO[t]}</option>
            ))}
          </select>
        </label>
        <label>
          <span className={etiqueta}>Cédula (opcional)</span>
          <input value={d.cedula} onChange={(e) => set("cedula", e.target.value)} placeholder="8-000-0000" className={campo} />
        </label>
        <label>
          <span className={etiqueta}>Registro / idoneidad (opcional)</span>
          <input value={d.idoneidad} onChange={(e) => set("idoneidad", e.target.value)} className={campo} />
        </label>
        <label>
          <span className={etiqueta}>Fecha de ingreso</span>
          <input type="date" required value={d.ingreso} onChange={(e) => set("ingreso", e.target.value)} className={campo} />
        </label>
      </div>

      <fieldset className="mt-4">
        <legend className={etiqueta}>¿Atiende también en otros centros? (opcional)</legend>
        <div className="flex flex-wrap gap-2">
          {centros
            .filter((c) => c.id !== d.principal)
            .map((c) => {
              const marcado = d.centros.includes(c.id);
              return (
                <button
                  type="button"
                  key={c.id}
                  aria-pressed={marcado}
                  onClick={() => alternarCentro(c.id)}
                  className={`rounded-full border px-3 py-1 text-xs font-medium ${marcado ? "border-brand bg-brand text-white" : "border-line bg-white text-gray-600 hover:border-brand hover:text-brand"}`}
                >
                  {c.name}
                </button>
              );
            })}
        </div>
      </fieldset>

      {error && <p role="alert" className="mt-3 text-sm text-red-700">{error}</p>}
      <div className="mt-4 flex flex-wrap items-center justify-between gap-2">
        <div>{editar && <BotonEstadoProfesional id={editar.id} activo onListo={onCerrar} />}</div>
        <div className="flex gap-2">
          <button type="button" onClick={onCerrar} className="rounded-lg border border-line bg-white px-3 py-2 text-sm text-gray-700">Cancelar</button>
          <button disabled={pendiente} className="rounded-lg bg-brand px-4 py-2 text-sm font-semibold text-white hover:bg-brand-dark disabled:opacity-60">
            {pendiente ? "Guardando…" : editar ? "Guardar cambios" : "Agregar profesional"}
          </button>
        </div>
      </div>
    </form>
  );
}
