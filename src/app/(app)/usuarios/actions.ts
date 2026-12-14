"use server";

import { revalidatePath } from "next/cache";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { ROLES } from "@/lib/roles";

const uuid = z.string().uuid();
export type Resultado = { error?: string };

function traducir(mensaje: string): string {
  if (mensaje.includes("No tiene permiso")) return "No tiene permiso para gestionar usuarios.";
  if (mensaje.includes("sí mismo") || mensaje.includes("propia cuenta")) return mensaje;
  return "No se pudo guardar el cambio. Intente de nuevo.";
}

/** Aprobar a una persona pendiente: activar su cuenta y darle el rol elegido. */
export async function aprobar(userId: string, rol: string): Promise<Resultado> {
  const id = uuid.safeParse(userId);
  const r = z.enum(ROLES).safeParse(rol);
  if (!id.success || !r.success) return { error: "Datos no válidos." };
  const supabase = await createClient();
  const a = await supabase.rpc("admin_set_activo", { p_user: id.data, p_activo: true });
  if (a.error) return { error: traducir(a.error.message) };
  const b = await supabase.rpc("admin_set_rol", { p_user: id.data, p_role: r.data, p_otorgar: true });
  if (b.error) return { error: traducir(b.error.message) };
  revalidatePath("/usuarios");
  revalidatePath("/");
  return {};
}

export async function cambiarRol(userId: string, rol: string, otorgar: boolean): Promise<Resultado> {
  const id = uuid.safeParse(userId);
  const r = z.enum(ROLES).safeParse(rol);
  if (!id.success || !r.success) return { error: "Datos no válidos." };
  const supabase = await createClient();
  const { error } = await supabase.rpc("admin_set_rol", { p_user: id.data, p_role: r.data, p_otorgar: otorgar });
  if (error) return { error: traducir(error.message) };
  revalidatePath("/usuarios");
  return {};
}

export async function cambiarActivo(userId: string, activo: boolean): Promise<Resultado> {
  const id = uuid.safeParse(userId);
  if (!id.success) return { error: "Datos no válidos." };
  const supabase = await createClient();
  const { error } = await supabase.rpc("admin_set_activo", { p_user: id.data, p_activo: activo });
  if (error) return { error: traducir(error.message) };
  revalidatePath("/usuarios");
  revalidatePath("/");
  return {};
}
