export const ROLES = ["gerencia", "administracion", "recepcion", "admin_sistema"] as const;
export type Rol = (typeof ROLES)[number];

export const ETIQUETA_ROL: Record<Rol, string> = {
  gerencia: "Gerencia",
  administracion: "Administración",
  recepcion: "Recepción",
  admin_sistema: "Admin. del sistema",
};

export function esRol(valor: string): valor is Rol {
  return (ROLES as readonly string[]).includes(valor);
}

export function etiquetaRol(valor: string): string {
  return esRol(valor) ? ETIQUETA_ROL[valor] : valor;
}
