"use server";

import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { esquemaEntrar, esquemaRegistro, mensajeAuth } from "@/lib/validacion";

export type EstadoForm = { error?: string; ok?: string };

export async function entrar(_prev: EstadoForm, formData: FormData): Promise<EstadoForm> {
  const datos = esquemaEntrar.safeParse(Object.fromEntries(formData));
  if (!datos.success) return { error: datos.error.issues[0]?.message };
  const supabase = await createClient();
  const { error } = await supabase.auth.signInWithPassword(datos.data);
  if (error) return { error: mensajeAuth(error.message) };
  redirect("/");
}

export async function registrarse(_prev: EstadoForm, formData: FormData): Promise<EstadoForm> {
  const datos = esquemaRegistro.safeParse(Object.fromEntries(formData));
  if (!datos.success) return { error: datos.error.issues[0]?.message };
  const supabase = await createClient();
  const sitio = process.env.NEXT_PUBLIC_SITE_URL ?? "http://localhost:3000";
  const { error } = await supabase.auth.signUp({
    email: datos.data.email,
    password: datos.data.password,
    options: {
      data: { full_name: datos.data.full_name },
      emailRedirectTo: `${sitio}/auth/callback`,
    },
  });
  if (error) return { error: mensajeAuth(error.message) };
  return {
    ok: "Cuenta creada. Revise su correo y confirme con el enlace. Después, Gerencia debe aprobar su acceso.",
  };
}
