import { NextResponse, type NextRequest } from "next/server";
import { createClient } from "@/lib/supabase/server";

/** Destino del enlace de confirmación de correo: canjea el código por una sesión. */
export async function GET(request: NextRequest) {
  const code = request.nextUrl.searchParams.get("code");
  const destino = request.nextUrl.clone();
  destino.search = "";
  if (code) {
    const supabase = await createClient();
    const { error } = await supabase.auth.exchangeCodeForSession(code);
    destino.pathname = error ? "/login" : "/";
  } else {
    destino.pathname = "/login";
  }
  return NextResponse.redirect(destino);
}
