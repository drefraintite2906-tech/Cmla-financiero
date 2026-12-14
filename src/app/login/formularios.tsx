"use client";

import { useActionState, useState } from "react";
import { entrar, registrarse, type EstadoForm } from "./actions";

const inicial: EstadoForm = {};

function Campo(props: { label: string; name: string; type?: string; autoComplete?: string }) {
  return (
    <label className="block">
      <span className="text-sm font-medium text-gray-700">{props.label}</span>
      <input
        required
        name={props.name}
        type={props.type ?? "text"}
        autoComplete={props.autoComplete}
        className="mt-1 block w-full rounded-lg border border-gray-300 bg-white px-3 py-2.5 text-gray-900 outline-none focus:border-brand focus:ring-2 focus:ring-brand/20"
      />
    </label>
  );
}

function Mensajes({ estado }: { estado: EstadoForm }) {
  if (estado.error) return <p role="alert" className="rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">{estado.error}</p>;
  if (estado.ok) return <p role="status" className="rounded-lg bg-green-50 px-3 py-2 text-sm text-green-800">{estado.ok}</p>;
  return null;
}

export function Formularios() {
  const [modo, setModo] = useState<"entrar" | "registro">("entrar");
  const [estadoEntrar, accionEntrar, entrando] = useActionState(entrar, inicial);
  const [estadoRegistro, accionRegistro, registrando] = useActionState(registrarse, inicial);

  return (
    <div className="space-y-6">
      <div className="grid grid-cols-2 rounded-lg bg-gray-100 p-1 text-sm font-medium">
        {(["entrar", "registro"] as const).map((m) => (
          <button
            key={m}
            type="button"
            onClick={() => setModo(m)}
            className={`rounded-md py-2 transition ${modo === m ? "bg-white text-brand shadow-sm" : "text-gray-600"}`}
          >
            {m === "entrar" ? "Iniciar sesión" : "Solicitar acceso"}
          </button>
        ))}
      </div>

      {modo === "entrar" ? (
        <form action={accionEntrar} className="space-y-4">
          <Campo label="Correo" name="email" type="email" autoComplete="email" />
          <Campo label="Contraseña" name="password" type="password" autoComplete="current-password" />
          <Mensajes estado={estadoEntrar} />
          <button disabled={entrando} className="w-full rounded-lg bg-brand py-2.5 font-semibold text-white hover:bg-brand-dark disabled:opacity-60">
            {entrando ? "Entrando…" : "Entrar"}
          </button>
        </form>
      ) : (
        <form action={accionRegistro} className="space-y-4">
          <Campo label="Nombre completo" name="full_name" autoComplete="name" />
          <Campo label="Correo" name="email" type="email" autoComplete="email" />
          <Campo label="Contraseña (mínimo 10 caracteres, con letras y números)" name="password" type="password" autoComplete="new-password" />
          <Mensajes estado={estadoRegistro} />
          <button disabled={registrando} className="w-full rounded-lg bg-brand py-2.5 font-semibold text-white hover:bg-brand-dark disabled:opacity-60">
            {registrando ? "Enviando…" : "Solicitar acceso"}
          </button>
          <p className="text-xs text-gray-500">Su cuenta quedará pendiente hasta que Gerencia la apruebe.</p>
        </form>
      )}
    </div>
  );
}
