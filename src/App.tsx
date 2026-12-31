const files = [
  { href: "Ozymandian_M0.rbxl", label: "Ozymandian_M0.rbxl", note: "Rebuilt place file. Open this in Studio." },
  { href: "Ozymandian_M0.rbxlx", label: "Ozymandian_M0.rbxlx", note: "Same place, XML format." },
  { href: "boot-fix.patch", label: "boot-fix.patch", note: "Source changes. Run git apply boot-fix.patch in your repo." },
];

export default function App() {
  return (
    <main className="min-h-screen bg-stone-950 px-6 py-12 text-stone-200">
      <div className="mx-auto max-w-xl">
        <h1 className="text-3xl font-bold text-amber-200">Ozymandian M0 boot fix</h1>
        <p className="mt-3 text-stone-400">
          Not yet tested in Roblox Studio. The offline tests and Rojo build pass.
        </p>

        <ul className="mt-8 space-y-3">
          {files.map((f) => (
            <li key={f.href}>
              <a
                href={f.href}
                download
                className="block rounded-lg border border-stone-700 p-4 hover:border-amber-300"
              >
                <span className="font-mono text-amber-200">{f.label}</span>
                <span className="mt-1 block text-sm text-stone-400">{f.note}</span>
              </a>
            </li>
          ))}
        </ul>

        <h2 className="mt-10 text-lg font-semibold">Test it</h2>
        <ol className="mt-3 list-decimal space-y-2 pl-5">
          <li>Open the .rbxl in Studio, then open View → Output.</li>
          <li>Press Play. You should see HP and stamina bars and a camera behind your character.</li>
          <li>If a red BOOT ERROR box appears, screenshot it along with Output.</li>
        </ol>

        <h2 className="mt-10 text-lg font-semibold">Controls</h2>
        <p className="mt-3">
          WASD move, hold middle mouse or Left Alt to look, click to attack, R heavy, right click
          block, Space dodge, Shift sprint, Q lock on, F flask, E revive.
        </p>
      </div>
    </main>
  );
}
