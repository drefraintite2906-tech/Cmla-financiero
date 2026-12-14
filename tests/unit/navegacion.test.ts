import { describe, expect, it } from "vitest";
import { esRutaPublica, menuPara, puedeEntrar } from "@/lib/navegacion";
import { etiquetaRol } from "@/lib/roles";
import { esquemaRegistro, mensajeAuth } from "@/lib/validacion";

describe("navegación por permisos", () => {
  it("sin permisos no hay menú", () => expect(menuPara([])).toEqual([]));
  it("Gerencia (usuarios.gestionar) ve Usuarios y accesos", () => {
    expect(menuPara(["finanzas.ver", "usuarios.gestionar"]).map((i) => i.href)).toEqual(["/", "/usuarios"]);
    expect(menuPara(["honorarios.ver", "usuarios.gestionar"]).map((i) => i.href)).toEqual(["/", "/profesionales", "/usuarios"]);
  });
  it("Recepción no ve Usuarios y accesos", () => {
    expect(menuPara(["produccion.registrar", "cobros.registrar"]).map((i) => i.href)).toEqual(["/"]);
  });
  it("solo /login y /auth/* son públicas", () => {
    expect(esRutaPublica("/login")).toBe(true);
    expect(esRutaPublica("/auth/callback")).toBe(true);
    expect(esRutaPublica("/")).toBe(false);
    expect(esRutaPublica("/usuarios")).toBe(false);
    expect(esRutaPublica("/loginx")).toBe(false);
  });
  it("cuenta inactiva o sin permisos no entra", () => {
    expect(puedeEntrar(null)).toBe(false);
    expect(puedeEntrar({ active: false, permisos: ["produccion.ver"] })).toBe(false);
    expect(puedeEntrar({ active: true, permisos: [] })).toBe(false);
    expect(puedeEntrar({ active: true, permisos: ["produccion.ver"] })).toBe(true);
  });
});

describe("roles y validación", () => {
  it("etiquetas en español", () => {
    expect(etiquetaRol("recepcion")).toBe("Recepción");
    expect(etiquetaRol("desconocido")).toBe("desconocido");
  });
  it("contraseña débil se rechaza", () => {
    expect(esquemaRegistro.safeParse({ full_name: "Ana Pérez", email: "a@b.com", password: "corta1" }).success).toBe(false);
    expect(esquemaRegistro.safeParse({ full_name: "Ana Pérez", email: "a@b.com", password: "sololetrasaqui" }).success).toBe(false);
    expect(esquemaRegistro.safeParse({ full_name: "Ana Pérez", email: " A@B.com ", password: "segura12345" }).success).toBe(true);
  });
  it("errores de Supabase en español", () => {
    expect(mensajeAuth("Invalid login credentials")).toBe("Correo o contraseña incorrectos.");
    expect(mensajeAuth("algo raro")).toMatch(/No se pudo/);
  });
});
