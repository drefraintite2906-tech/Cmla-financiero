import Image from "next/image";
import { redirect } from "next/navigation";
import { obtenerPerfil } from "@/lib/perfil";
import { Formularios } from "./formularios";

export const metadata = { title: "Iniciar sesión · CMLA Finanzas" };

export default async function LoginPage() {
  if (await obtenerPerfil()) redirect("/");
  return (
    <main className="flex min-h-screen items-center justify-center bg-panel px-4 py-12">
      <div className="w-full max-w-md rounded-2xl border border-line bg-white p-8">
        <Image src="/logo-cmla.jpg" alt="Centro Médico Los Andes" width={665} height={332} priority className="mx-auto h-auto w-56" />
        <h1 className="mt-6 text-center font-display text-xl font-bold text-gray-900">Gestión financiera</h1>
        <p className="mb-6 text-center text-sm text-gray-500">Acceso solo para personal autorizado</p>
        <Formularios />
      </div>
    </main>
  );
}
