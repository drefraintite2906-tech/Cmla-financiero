import Link from "next/link";
import { obtenerPerfil } from "@/lib/perfil";
import { createClient } from "@/lib/supabase/server";

export const metadata = { title: "Inicio · CMLA Finanzas" };

export default async function InicioPage() {
  const perfil = (await obtenerPerfil())!;
  const gestionaUsuarios = perfil.permisos.includes("usuarios.gestionar");

  let pendientes = 0;
  if (gestionaUsuarios) {
    const supabase = await createClient();
    const { data } = await supabase.rpc("admin_listar_usuarios");
    pendientes = (data ?? []).filter((u: { active: boolean; roles: string[] }) => !u.active || u.roles.length === 0).length;
  }

  return (
    <div className="space-y-6">
      <div>
        <h1 className="font-display text-2xl font-bold text-gray-900">Bienvenido, {perfil.full_name.split(" ")[0]}</h1>
        <p className="text-sm text-gray-500">Centro Médico Los Andes · Sistema de gestión financiera</p>
      </div>

      {gestionaUsuarios && (
        <Link href="/usuarios" className="block rounded-xl border border-line bg-white p-6 hover:border-brand">
          <p className="text-sm font-medium text-gray-500">Solicitudes de acceso pendientes</p>
          <p className={`mt-1 font-display text-4xl font-bold ${pendientes > 0 ? "text-brand" : "text-gray-900"}`}>{pendientes}</p>
          <p className="mt-1 text-sm text-gray-500">Revisar usuarios y accesos →</p>
        </Link>
      )}

      <div className="rounded-xl border border-dashed border-line bg-white p-6">
        <p className="font-semibold text-gray-900">Panel financiero</p>
        <p className="mt-1 text-sm text-gray-600">
          Los indicadores de producción, cobros, egresos y resultados se mostrarán aquí cuando existan los módulos de
          registro (Fases 3 a 8). No se muestran cifras simuladas.
        </p>
      </div>
    </div>
  );
}
