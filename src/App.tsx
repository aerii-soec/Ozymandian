// The game is the Roblox place file; this page only hands it over.
export default function App() {
  return (
    <main className="flex min-h-screen flex-col items-center justify-center gap-5 bg-stone-900 p-6 text-center text-amber-100">
      <h1 className="font-serif text-4xl">Ozymandian</h1>
      <p className="max-w-sm text-stone-300">A Roblox Studio place. Download it, open it in Studio and press Play.</p>
      <a
        href="./Ozymandian.rbxlx"
        download="Ozymandian.rbxlx"
        className="rounded bg-amber-700 px-6 py-3 font-semibold text-white hover:bg-amber-600"
      >
        Download Ozymandian.rbxlx
      </a>
    </main>
  );
}
