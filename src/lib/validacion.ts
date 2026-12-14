import { z } from "zod";

export const esquemaEntrar = z.object({
  email: z.string().trim().toLowerCase().email("Correo no válido"),
  password: z.string().min(1, "Escriba su contraseña"),
});

export const esquemaRegistro = z.object({
  full_name: z.string().trim().min(3, "Escriba su nombre completo").max(120),
  email: z.string().trim().toLowerCase().email("Correo no válido"),
  password: z
    .string()
    .min(10, "La contraseña debe tener al menos 10 caracteres")
    .regex(/[A-Za-z]/, "Incluya al menos una letra")
    .regex(/[0-9]/, "Incluya al menos un número"),
});

/** Traduce los errores más comunes de Supabase Auth al español. */
export function mensajeAuth(mensaje: string | undefined): string {
  const m = (mensaje ?? "").toLowerCase();
  if (m.includes("invalid login credentials")) return "Correo o contraseña incorrectos.";
  if (m.includes("email not confirmed")) return "Primero confirme su correo con el enlace que le enviamos.";
  if (m.includes("already registered")) return "Ese correo ya tiene una cuenta.";
  if (m.includes("rate limit")) return "Demasiados intentos. Espere unos minutos e intente de nuevo.";
  return "No se pudo completar la operación. Intente de nuevo.";
}
