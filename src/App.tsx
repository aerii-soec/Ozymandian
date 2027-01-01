const files = [
  { href: "./Ozymandian-Latest.rbxlx", name: "Ozymandian-Latest.rbxlx", note: "Open in Roblox Studio and press Play." },
  { href: "./ozymandian-roblox-game.zip", name: "ozymandian-roblox-game.zip", note: "Rojo project: sources, tests and README." },
];

export default function App() {
  return (
    <main className="min-h-screen bg-stone-950 px-6 py-16 text-stone-200">
      <div className="mx-auto max-w-lg">
        <h1 className="text-3xl font-semibold text-amber-200">Ozymandian</h1>
        <p className="mt-2 text-stone-400">Roblox project files, Phase 1: architecture and data engine.</p>
        <ul className="mt-8 space-y-3">
          {files.map((file) => (
            <li key={file.name}>
              <a href={file.href} download={file.name} className="block rounded-lg border border-stone-700 p-4 hover:border-amber-300">
                <span className="font-mono text-amber-100">{file.name}</span>
                <span className="mt-1 block text-sm text-stone-400">{file.note}</span>
              </a>
            </li>
          ))}
        </ul>
      </div>
    </main>
  );
}
