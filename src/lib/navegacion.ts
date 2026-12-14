/** Rutas que no requieren sesión. */
export function esRutaPublica(pathname: string): boolean {
  return pathname === "/login" || pathname.startsWith("/auth/");
}

export type ItemMenu = { href: string; etiqueta: string; descripcion: string };

/** Menú según los permisos vigentes del usuario. Sin permisos, sin menú. */
export function menuPara(permisos: readonly string[]): ItemMenu[] {
  const p = new Set(permisos);
  const items: ItemMenu[] = [];
  if (p.size > 0) items.push({ href: "/", etiqueta: "Inicio", descripcion: "Resumen" });
  if (p.has("honorarios.ver"))
    items.push({ href: "/profesionales", etiqueta: "Profesionales y centros", descripcion: "Profesionales por centro de producción" });
  if (p.has("usuarios.gestionar"))
    items.push({ href: "/usuarios", etiqueta: "Usuarios y accesos", descripcion: "Aprobar y asignar roles" });
  return items;
}

/** Un usuario puede usar la aplicación si está activo y tiene al menos un permiso. */
export function puedeEntrar(perfil: { active: boolean; permisos: readonly string[] } | null): boolean {
  return Boolean(perfil?.active && perfil.permisos.length > 0);
}
