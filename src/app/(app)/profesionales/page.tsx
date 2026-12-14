import { redirect } from "next/navigation";
import { obtenerPerfil } from "@/lib/perfil";
import { createClient } from "@/lib/supabase/server";
import type { Asignacion, Centro, Profesional } from "@/lib/profesionales";
import { PanelProfesionales } from "./panel";

export const metadata = { title: "Profesionales y centros · CMLA Finanzas" };

export default async function ProfesionalesPage() {
  const perfil = (await obtenerPerfil())!;
  if (!perfil.permisos.includes("honorarios.ver")) redirect("/");

  const supabase = await createClient();
  const [c, p, a] = await Promise.all([
    supabase.from("specialties").select("id, code, name, area, active").order("name"),
    supabase
      .from("professionals")
      .select("id, full_name, id_document, license_number, primary_specialty_id, professional_type, contract_type, active, joined_on, left_on")
      .order("full_name"),
    supabase.from("professional_centers").select("professional_id, specialty_id, active"),
  ]);
  const error = c.error || p.error || a.error;

  return (
    <div className="space-y-6">
      <div>
        <h1 className="font-display text-2xl font-bold text-gray-900">Profesionales y centros de producción</h1>
        <p className="text-sm text-gray-500">
          Cada profesional queda registrado en el centro donde produce: Odontología, Medicina general, Laboratorio y los
          demás. Un profesional puede estar en más de un centro. Nada se borra: se desactiva y queda en la auditoría.
        </p>
      </div>
      {error && <p className="rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">No se pudo cargar la información.</p>}
      <PanelProfesionales
        centros={(c.data ?? []) as Centro[]}
        profesionales={(p.data ?? []) as Profesional[]}
        asignaciones={(a.data ?? []) as Asignacion[]}
        puedeGestionar={perfil.permisos.includes("honorarios.gestionar")}
        puedeCrearCentros={perfil.permisos.includes("catalogos.gestionar")}
      />
    </div>
  );
}
