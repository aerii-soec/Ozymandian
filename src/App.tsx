import game from "../release/Ozymandian Latest.rbxlx?raw";
import patch from "../release/phase9-10.patch?raw";

function download(name: string, content: string) {
  const url = URL.createObjectURL(new Blob([content], { type: "application/octet-stream" }));
  const link = document.createElement("a");
  link.href = url;
  link.download = name;
  link.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

const size = (content: string) => `${Math.round(new Blob([content]).size / 1024)} KB`;

const controls = [
  ["N / Select / MAP", "World map and fast travel"],
  ["B / MARK", "Place or lift a beacon"],
  ["E", "Gather, take gear, rest"],
];

export default function App() {
  return (
    <main className="min-h-screen bg-stone-950 px-6 py-16 font-serif text-amber-100">
      <div className="mx-auto max-w-xl space-y-10">
        <header className="space-y-2">
          <h1 className="text-4xl tracking-widest">OZYMANDIAN</h1>
          <p className="text-amber-100/60">Phases 9 and 10: open world, biomes, weather, field bosses, compass and map</p>
        </header>

        <div className="space-y-3">
          <button
            onClick={() => download("Ozymandian Latest.rbxlx", game)}
            className="w-full rounded bg-amber-600 px-5 py-4 text-lg text-stone-950 hover:bg-amber-500"
          >
            Download the game (.rbxlx, {size(game)})
          </button>
          <button
            onClick={() => download("phase9-10.patch", patch)}
            className="w-full rounded border border-amber-100/30 px-5 py-3 hover:bg-amber-100/10"
          >
            Download the source patch ({size(patch)})
          </button>
        </div>

        <section className="space-y-2 text-sm text-amber-100/80">
          <h2 className="text-lg text-amber-100">Play</h2>
          <p>Open the .rbxlx in Roblox Studio and press Play. All five regions are unlocked for playtesting.</p>
          <dl>
            {controls.map(([key, action]) => (
              <div key={key} className="flex gap-4 border-b border-amber-100/10 py-1">
                <dt className="w-40 shrink-0 text-amber-400">{key}</dt>
                <dd>{action}</dd>
              </div>
            ))}
          </dl>
        </section>

        <section className="space-y-2 text-sm text-amber-100/80">
          <h2 className="text-lg text-amber-100">Apply to your repository</h2>
          <code className="block rounded bg-black/50 p-3">git apply phase9-10.patch</code>
          <p>
            The patch holds source and tests, not the built place file. Rebuild with Rojo, or copy the downloaded game
            into roblox-game/build.
          </p>
        </section>
      </div>
    </main>
  );
}
