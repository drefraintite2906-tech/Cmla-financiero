import { describe, expect, it } from "vitest";
import { agruparPorCentro, centrosDe, esquemaCentro, esquemaProfesional, type Centro, type Profesional } from "@/lib/profesionales";

const centros: Centro[] = [
  { id: 1, code: "MG", name: "Medicina general", area: "medica", active: true },
  { id: 3, code: "ODO", name: "Odontología", area: "odontologica", active: true },
  { id: 9, code: "VIEJO", name: "Centro cerrado", area: "otra", active: false },
];
const base = { id_document: null, license_number: null, contract_type: "planilla", joined_on: "2026-01-01", left_on: null } as const;
const pros: Profesional[] = [
  { ...base, id: "a", full_name: "Dra. Zoila", primary_specialty_id: 3, professional_type: "odontologo", active: true },
  { ...base, id: "b", full_name: "Dr. Alberto", primary_specialty_id: 1, professional_type: "medico_general", active: true },
  { ...base, id: "c", full_name: "Dr. Retirado", primary_specialty_id: 1, professional_type: "medico_general", active: false },
];
const asig = [
  { professional_id: "a", specialty_id: 3, active: true },
  { professional_id: "b", specialty_id: 1, active: true },
  { professional_id: "b", specialty_id: 3, active: true },
  { professional_id: "c", specialty_id: 1, active: true },
  { professional_id: "a", specialty_id: 1, active: false },
];

describe("profesionales por centro", () => {
  const g = agruparPorCentro(centros, pros, asig);
  it("solo centros activos, el de más profesionales primero", () => expect(g.map((c) => c.code)).toEqual(["ODO", "MG"]));
  it("ordena por nombre y marca el centro principal", () => {
    expect(g[0].profesionales.map((p) => [p.full_name, p.principal])).toEqual([["Dr. Alberto", false], ["Dra. Zoila", true]]);
  });
  it("no muestra retirados ni asignaciones desactivadas", () => expect(g[1].profesionales.map((p) => p.id)).toEqual(["b"]));
  it("centros de un profesional, principal primero", () => expect(centrosDe(pros[1], asig)).toEqual([1, 3]));
  it("valida datos del formulario", () => {
    const ok = { id: null, nombre: "Dra. Ana", cedula: "", idoneidad: "", tipo: "odontologo", contrato: "planilla", ingreso: "2026-12-14", principal: 3, centros: [] };
    expect(esquemaProfesional.safeParse(ok).success).toBe(true);
    expect(esquemaProfesional.safeParse({ ...ok, nombre: "A" }).success).toBe(false);
    expect(esquemaProfesional.safeParse({ ...ok, principal: 0 }).success).toBe(false);
    expect(esquemaCentro.safeParse({ nombre: "Cardiología", area: "medica" }).success).toBe(true);
    expect(esquemaCentro.safeParse({ nombre: "Ca", area: "medica" }).success).toBe(false);
  });
});
