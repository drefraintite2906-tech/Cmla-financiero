import Image from "next/image";
import Link from "next/link";
import { redirect } from "next/navigation";
import { obtenerPerfil } from "@/lib/perfil";
import { menuPara, puedeEntrar } from "@/lib/navegacion";
import { etiquetaRol } from "@/lib/roles";
import { cerrarSesion } from "@/app/actions";

export default async function AppLayout({ children }: { children: React.ReactNode }) {
  const perfil = await obtenerPerfil();
  if (!perfil) redirect("/login");
  if (!puedeEntrar(perfil)) redirect("/pendiente");
  const menu = menuPara(perfil.permisos);

  return (
    <div className="min-h-screen bg-panel md:flex">
      <aside className="border-b border-line bg-white md:min-h-screen md:w-64 md:border-b-0 md:border-r">
        <div className="flex items-center justify-between px-5 py-4 md:block">
          <Image src="/logo-cmla.jpg" alt="Centro Médico Los Andes" width={665} height={332} className="h-auto w-36 md:w-44" />
          <p className="hidden text-xs font-medium uppercase tracking-wide text-gray-400 md:mt-2 md:block">Gestión financiera</p>
        </div>
        <nav className="flex gap-1 overflow-x-auto px-3 pb-3 md:flex-col md:pb-0">
          {menu.map((item) => (
            <Link key={item.href} href={item.href} className="whitespace-nowrap rounded-lg px-3 py-2 text-sm font-medium text-gray-700 hover:bg-brand-light hover:text-brand">
              {item.etiqueta}
            </Link>
          ))}
        </nav>
      </aside>
      <div className="flex-1">
        <header className="flex items-center justify-end gap-4 border-b border-line bg-white px-6 py-3">
          <div className="text-right">
            <p className="text-sm font-semibold text-gray-900">{perfil.full_name}</p>
            <p className="text-xs text-gray-500">{perfil.roles.map(etiquetaRol).join(" · ")}</p>
          </div>
          <form action={cerrarSesion}>
            <button className="rounded-lg border border-line px-3 py-1.5 text-sm text-gray-700 hover:bg-panel">Salir</button>
          </form>
        </header>
        <main className="mx-auto max-w-6xl px-6 py-8">{children}</main>
      </div>
    </div>
  );
}
