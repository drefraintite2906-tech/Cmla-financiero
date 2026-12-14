import { cache } from "react";
import { createClient } from "@/lib/supabase/server";

export type Perfil = {
  id: string;
  full_name: string;
  email: string;
  active: boolean;
  roles: string[];
  permisos: string[];
};

/** Perfil, roles vigentes y permisos del usuario actual, leídos de la base de datos. */
export const obtenerPerfil = cache(async (): Promise<Perfil | null> => {
  const supabase = await createClient();
  const { data: claims } = await supabase.auth.getClaims();
  if (!claims?.claims?.sub) return null;
  const { data, error } = await supabase.rpc("mi_perfil");
  if (error || !data || data.length === 0) return null;
  return data[0] as Perfil;
});
