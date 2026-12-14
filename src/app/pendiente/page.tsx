import Image from "next/image";
import { redirect } from "next/navigation";
import { obtenerPerfil } from "@/lib/perfil";
import { puedeEntrar } from "@/lib/navegacion";
import { cerrarSesion } from "@/app/actions";

export const metadata = { title: "Acceso pendiente · CMLA Finanzas" };

export default async function PendientePage() {
  const perfil = await obtenerPerfil();
  if (!perfil) redirect("/login");
  if (puedeEntrar(perfil)) redirect("/");
  return (
    <main className="flex min-h-screen items-center justify-center bg-panel px-4">
      <div className="w-full max-w-md rounded-2xl border border-line bg-white p-8 text-center">
        <Image src="/logo-cmla.jpg" alt="Centro Médico Los Andes" width={665} height={332} className="mx-auto h-auto w-44" />
        <h1 className="mt-6 font-display text-xl font-bold text-gray-900">Acceso pendiente de aprobación</h1>
        <p className="mt-2 text-sm text-gray-600">
          Hola, {perfil.full_name}. Su cuenta ({perfil.email}) está registrada, pero Gerencia todavía no le ha dado
          acceso. Cuando lo haga, podrá entrar con su correo y contraseña.
        </p>
        <form action={cerrarSesion} className="mt-6">
          <button className="rounded-lg border border-line px-4 py-2 text-sm font-medium text-gray-700 hover:bg-panel">Cerrar sesión</button>
        </form>
      </div>
    </main>
  );
}
