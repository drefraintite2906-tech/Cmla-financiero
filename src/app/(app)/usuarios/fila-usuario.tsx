"use client";

import { useState, useTransition } from "react";
import { ETIQUETA_ROL, ROLES, type Rol } from "@/lib/roles";
import { aprobar, cambiarActivo, cambiarRol, type Resultado } from "./actions";

export type UsuarioFila = { id: string; full_name: string; email: string; active: boolean; created_at: string; roles: string[] };

export function FilaUsuario({ u, esYo }: { u: UsuarioFila; esYo: boolean }) {
  const [pendiente, iniciar] = useTransition();
  const [error, setError] = useState<string>();
  const [rolNuevo, setRolNuevo] = useState<Rol>("recepcion");
  const pendienteAprobacion = !u.active || u.roles.length === 0;
  const desactivado = !u.active && u.roles.length > 0;

  const ejecutar = (fn: () => Promise<Resultado>) =>
    iniciar(async () => {
      const r = await fn();
      setError(r.error);
    });

  return (
    <li className="flex flex-col gap-3 px-5 py-4 lg:flex-row lg:items-center lg:justify-between">
      <div className="min-w-0">
        <p className="font-medium text-gray-900">
          {u.full_name} {esYo && <span className="text-xs font-normal text-gray-400">(usted)</span>}
        </p>
        <p className="truncate text-sm text-gray-500">{u.email}</p>
        <p className="mt-1 text-xs text-gray-400">Registrado el {new Date(u.created_at).toLocaleDateString("es-PA", { timeZone: "America/Panama" })}</p>
        {error && <p role="alert" className="mt-1 text-sm text-red-700">{error}</p>}
      </div>

      {pendienteAprobacion ? (
        <div className="flex flex-wrap items-center gap-2">
          <span className="rounded-full bg-amber-50 px-2.5 py-1 text-xs font-medium text-amber-800">
            {desactivado ? "Desactivado" : u.active ? "Sin rol" : "Pendiente"}
          </span>
          <select value={rolNuevo} onChange={(e) => setRolNuevo(e.target.value as Rol)} className="rounded-lg border border-line px-2 py-1.5 text-sm">
            {ROLES.map((r) => (
              <option key={r} value={r}>{ETIQUETA_ROL[r]}</option>
            ))}
          </select>
          <button disabled={pendiente} onClick={() => ejecutar(() => aprobar(u.id, rolNuevo))} className="rounded-lg bg-brand px-3 py-1.5 text-sm font-semibold text-white hover:bg-brand-dark disabled:opacity-60">
            {desactivado ? "Reactivar" : "Aprobar"}
          </button>
        </div>
      ) : (
        <div className="flex flex-wrap items-center gap-2">
          {ROLES.map((r) => {
            const tiene = u.roles.includes(r);
            return (
              <button
                key={r}
                disabled={pendiente || (esYo && r === "gerencia")}
                onClick={() => ejecutar(() => cambiarRol(u.id, r, !tiene))}
                title={tiene ? "Clic para retirar este rol" : "Clic para dar este rol"}
                className={`rounded-full border px-2.5 py-1 text-xs font-medium disabled:cursor-not-allowed disabled:opacity-60 ${tiene ? "border-brand bg-brand-light text-brand" : "border-line text-gray-400 hover:text-gray-700"}`}
              >
                {ETIQUETA_ROL[r]}
              </button>
            );
          })}
          {!esYo && (
            <button disabled={pendiente} onClick={() => ejecutar(() => cambiarActivo(u.id, false))} className="ml-2 rounded-lg border border-red-200 px-3 py-1.5 text-xs font-medium text-red-700 hover:bg-red-50 disabled:opacity-60">
              Desactivar
            </button>
          )}
        </div>
      )}
    </li>
  );
}
