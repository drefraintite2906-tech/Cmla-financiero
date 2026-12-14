"use server";

import { revalidatePath } from "next/cache";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { esquemaCentro, esquemaProfesional, type DatosProfesional } from "@/lib/profesionales";

export type Resultado = { error?: string };

const CONOCIDOS = [
  "No tiene permiso",
  "Ya existe un centro",
  "El nombre del centro",
  "Escriba el nombre completo",
  "Elija el centro",
  "Uno de los centros",
  "no encontrado",
];

function traducir(mensaje: string): string {
  if (mensaje.includes("professionals_id_document_key")) return "Ya hay un profesional registrado con esa cédula.";
  if (CONOCIDOS.some((c) => mensaje.includes(c))) return mensaje.endsWith(".") ? mensaje : `${mensaje}.`;
  return "No se pudo guardar. Intente de nuevo.";
}

export async function guardarProfesional(datos: DatosProfesional): Promise<Resultado> {
  const d = esquemaProfesional.safeParse(datos);
  if (!d.success) return { error: d.error.issues[0]?.message ?? "Datos no válidos." };
  const v = d.data;
  const supabase = await createClient();
  const { error } = await supabase.rpc("guardar_profesional", {
    p_id: v.id,
    p_nombre: v.nombre,
    p_cedula: v.cedula,
    p_idoneidad: v.idoneidad,
    p_tipo: v.tipo,
    p_contrato: v.contrato,
    p_ingreso: v.ingreso,
    p_centro_principal: v.principal,
    p_centros: v.centros,
  });
  if (error) return { error: traducir(error.message) };
  revalidatePath("/profesionales");
  return {};
}

export async function cambiarEstadoProfesional(id: string, activo: boolean): Promise<Resultado> {
  if (!z.string().uuid().safeParse(id).success) return { error: "Datos no válidos." };
  const supabase = await createClient();
  const { error } = await supabase.rpc("cambiar_estado_profesional", { p_id: id, p_activo: activo });
  if (error) return { error: traducir(error.message) };
  revalidatePath("/profesionales");
  return {};
}

export async function crearCentro(nombre: string, area: string): Promise<Resultado> {
  const d = esquemaCentro.safeParse({ nombre, area });
  if (!d.success) return { error: d.error.issues[0]?.message ?? "Datos no válidos." };
  const supabase = await createClient();
  const { error } = await supabase.rpc("crear_centro", { p_nombre: d.data.nombre, p_area: d.data.area });
  if (error) return { error: traducir(error.message) };
  revalidatePath("/profesionales");
  return {};
}

export async function cambiarEstadoCentro(id: number, activo: boolean): Promise<Resultado> {
  if (!Number.isInteger(id) || id <= 0) return { error: "Datos no válidos." };
  const supabase = await createClient();
  const { error } = await supabase.rpc("cambiar_estado_centro", { p_id: id, p_activo: activo });
  if (error) return { error: traducir(error.message) };
  revalidatePath("/profesionales");
  return {};
}
