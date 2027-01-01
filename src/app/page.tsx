/* eslint-disable @next/next/no-img-element */
const files = [
  { href: "/Ozymandian-Latest.rbxlx", label: "Download the place (.rbxlx)" },
  { href: "/ozymandian-roblox-source.zip", label: "Download the Luau source (.zip)" },
];

export default function HomePage() {
  return (
    <main className="mx-auto min-h-screen max-w-3xl px-6 py-12">
      <h1 className="text-4xl font-semibold text-slate-950">Ozymandian: Phases 11 and 12</h1>
      <p className="mt-3 text-slate-700">
        Progression core, boss framework, and the two gatekeepers of the Wastes: Khem-Ra and Ankh-Vor. The game runs in
        Roblox Studio. This page only hands you the files.
      </p>
      <div className="mt-6 flex flex-wrap gap-3">
        {files.map((file) => (
          <a key={file.href} href={file.href} download className="rounded-lg bg-slate-900 px-5 py-3 text-white hover:bg-slate-700">
            {file.label}
          </a>
        ))}
      </div>
      <img src="/boss-render.png" alt="Preview renders of the Khem-Ra and Ankh-Vor voxel rigs" className="mt-8 w-full rounded-xl" />
      <p className="mt-2 text-sm text-slate-600">Offline renders of the in-game rig geometry, not Studio screenshots.</p>
    </main>
  );
}
