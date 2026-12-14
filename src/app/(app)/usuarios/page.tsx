import { redirect } from "next/navigation";
import { obtenerPerfil } from "@/lib/perfil";
import { createClient } from "@/lib/supabase/server";
import { FilaUsuario, type UsuarioFila } from "./fila-usuario";

export const metadata = { title: "Usuarios y accesos · CMLA Finanzas" };

export default async function UsuariosPage() {
  const perfil = (await obtenerPerfil())!;
  if (!perfil.permisos.includes("usuarios.gestionar")) redirect("/");

  const supabase = await createClient();
  const { data, error } = await supabase.rpc("admin_listar_usuarios");
  const usuarios = (data ?? []) as UsuarioFila[];
  const pendientes = usuarios.filter((u) => !u.active || u.roles.length === 0);
  const activos = usuarios.filter((u) => u.active && u.roles.length > 0);
  const inactivos = usuarios.filter((u) => !u.active && u.roles.length > 0);

  return (
    <div className="space-y-8">
      <div>
        <h1 className="font-display text-2xl font-bold text-gray-900">Usuarios y accesos</h1>
        <p className="text-sm text-gray-500">
          Las personas solicitan acceso desde la pantalla de inicio de sesión. Usted decide quién entra y con qué rol.
          Todos los cambios quedan en la auditoría.
        </p>
      </div>
      {error && <p className="rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">No se pudo cargar la lista de usuarios.</p>}

      <Seccion titulo="Solicitudes pendientes" vacio="No hay solicitudes pendientes." usuarios={pendientes.filter((u) => !inactivos.includes(u))} yo={perfil.id} />
      <Seccion titulo="Usuarios activos" vacio="No hay usuarios activos." usuarios={activos} yo={perfil.id} />
      {inactivos.length > 0 && <Seccion titulo="Desactivados" vacio="" usuarios={inactivos} yo={perfil.id} />}
    </div>
  );
}

function Seccion({ titulo, vacio, usuarios, yo }: { titulo: string; vacio: string; usuarios: UsuarioFila[]; yo: string }) {
  return (
    <section>
      <h2 className="mb-2 text-sm font-semibold uppercase tracking-wide text-gray-500">{titulo} ({usuarios.length})</h2>
      <div className="rounded-xl border border-line bg-white">
        {usuarios.length === 0 ? (
          <p className="px-5 py-6 text-sm text-gray-500">{vacio}</p>
        ) : (
          <ul className="divide-y divide-line">
            {usuarios.map((u) => (
              <FilaUsuario key={u.id} u={u} esYo={u.id === yo} />
            ))}
          </ul>
        )}
      </div>
    </section>
  );
}
