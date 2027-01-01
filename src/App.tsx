const added = [
  ["Lore", "32 item histories, ten readable monuments, and a two-sided inspect card."],
  ["People", "Mika, Kaelen, Vael and the Maiden, with branching dialogue and quests that save."],
  ["Bosses", "Three new bosses beside the Colossus, each leaving a Remembrance."],
  ["Endings", "Three endings, cutscenes, credits and New Game+."],
];

const files = [
  { href: "./Ozymandian-Latest.rbxlx", name: "Ozymandian-Latest.rbxlx", label: "Download the game (.rbxlx)" },
  { href: "./Ozymandian-source.zip", name: "Ozymandian-source.zip", label: "Download the project source (.zip)" },
];

export default function App() {
  return (
    <main className="min-h-screen bg-stone-950 px-6 py-16 font-serif text-amber-50">
      <div className="mx-auto max-w-xl">
        <h1 className="text-5xl tracking-widest text-amber-300">OZYMANDIAN</h1>
        <p className="mt-2 text-stone-400">Roblox place build: phases 6 to 8</p>

        <div className="mt-8 flex flex-col gap-3">
          {files.map((file) => (
            <a
              key={file.name}
              href={file.href}
              download={file.name}
              className="rounded border border-amber-700 px-5 py-3 text-center hover:bg-amber-900/40 focus-visible:outline-2 focus-visible:outline-amber-300"
            >
              {file.label}
            </a>
          ))}
        </div>

        <ol className="mt-10 list-decimal space-y-1 pl-5 text-stone-300">
          <li>Open the .rbxlx in Roblox Studio and press Play.</li>
          <li>To test saving, publish the place and enable Studio access to API services.</li>
        </ol>

        <dl className="mt-10 space-y-4">
          {added.map(([term, detail]) => (
            <div key={term}>
              <dt className="text-amber-300">{term}</dt>
              <dd className="text-stone-400">{detail}</dd>
            </div>
          ))}
        </dl>
      </div>
    </main>
  );
}
