import { z } from "zod";

export const TIPOS = ["medico_general", "especialista", "odontologo", "ortodoncista", "psicologo", "tecnologo", "otro"] as const;
export const CONTRATOS = ["planilla", "servicios_profesionales", "alquiler_consultorio", "mixto"] as const;
export const AREAS = ["medica", "odontologica", "diagnostica", "ocupacional", "salud_mental", "otra"] as const;

export const ETIQUETA_TIPO: Record<(typeof TIPOS)[number], string> = {
  medico_general: "Médico general",
  especialista: "Médico especialista",
  odontologo: "Odontólogo(a)",
  ortodoncista: "Ortodoncista",
  psicologo: "Psicólogo(a)",
  tecnologo: "Tecnólogo(a) / laboratorista",
  otro: "Otro",
};
export const ETIQUETA_CONTRATO: Record<(typeof CONTRATOS)[number], string> = {
  planilla: "Planilla",
  servicios_profesionales: "Servicios profesionales",
  alquiler_consultorio: "Alquiler de consultorio",
  mixto: "Mixto",
};
export const ETIQUETA_AREA: Record<(typeof AREAS)[number], string> = {
  medica: "Médica",
  odontologica: "Odontológica",
  diagnostica: "Diagnóstico",
  ocupacional: "Ocupacional",
  salud_mental: "Salud mental",
  otra: "Otra",
};

export type Centro = { id: number; code: string; name: string; area: (typeof AREAS)[number]; active: boolean };
export type Profesional = {
  id: string;
  full_name: string;
  id_document: string | null;
  license_number: string | null;
  primary_specialty_id: number;
  professional_type: (typeof TIPOS)[number];
  contract_type: (typeof CONTRATOS)[number];
  active: boolean;
  joined_on: string;
  left_on: string | null;
};
export type Asignacion = { professional_id: string; specialty_id: number; active: boolean };

export type CentroConProfesionales = Centro & { profesionales: (Profesional & { principal: boolean })[] };

/** Agrupa los profesionales activos por centro de producción, en orden alfabético. */
export function agruparPorCentro(centros: Centro[], profesionales: Profesional[], asignaciones: Asignacion[]): CentroConProfesionales[] {
  const porId = new Map(profesionales.filter((p) => p.active).map((p) => [p.id, p]));
  return centros
    .filter((c) => c.active)
    .map((c) => ({
      ...c,
      profesionales: asignaciones
        .filter((a) => a.active && a.specialty_id === c.id && porId.has(a.professional_id))
        .map((a) => {
          const p = porId.get(a.professional_id)!;
          return { ...p, principal: p.primary_specialty_id === c.id };
        })
        .sort((a, b) => a.full_name.localeCompare(b.full_name, "es")),
    }))
    .sort((a, b) => b.profesionales.length - a.profesionales.length || a.name.localeCompare(b.name, "es"));
}

/** Centros activos de un profesional (el principal primero). */
export function centrosDe(p: Profesional, asignaciones: Asignacion[]): number[] {
  const ids = asignaciones.filter((a) => a.active && a.professional_id === p.id).map((a) => a.specialty_id);
  return [p.primary_specialty_id, ...ids.filter((id) => id !== p.primary_specialty_id)];
}

export const esquemaProfesional = z.object({
  id: z.string().uuid().nullable(),
  nombre: z.string().trim().min(3, "Escriba el nombre completo del profesional."),
  cedula: z.string().trim().max(30),
  idoneidad: z.string().trim().max(30),
  tipo: z.enum(TIPOS),
  contrato: z.enum(CONTRATOS),
  ingreso: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, "Fecha de ingreso no válida."),
  principal: z.number().int().positive("Elija el centro de producción principal."),
  centros: z.array(z.number().int().positive()),
});
export type DatosProfesional = z.infer<typeof esquemaProfesional>;

export const esquemaCentro = z.object({
  nombre: z.string().trim().min(3, "El nombre del centro debe tener al menos 3 letras.").max(60),
  area: z.enum(AREAS),
});
