import patch from "../m0-validation.patch?raw";
import place from "../build/Ozymandian_M0.rbxlx?raw";
import checklist from "../09- Production and Roadmap/M0 Manual Validation Checklist.md?raw";
import report from "../09- Production and Roadmap/M0 Manual Validation Report Template.md?raw";
import guide from "../roblox/MANUAL_TESTING_GUIDE.md?raw";

const files = [
  { name: "m0-validation.patch", body: patch, note: "All repo changes, including both rebuilt place files." },
  { name: "Ozymandian_M0.rbxlx", body: place, note: "Place file built from the updated source." },
  { name: "M0 Manual Validation Checklist.md", body: checklist, note: "Criteria, scenarios and evidence." },
  { name: "M0 Manual Validation Report Template.md", body: report, note: "Copy into a dated changelog entry." },
  { name: "MANUAL_TESTING_GUIDE.md", body: guide, note: "Short operating guide." },
];

function download(name: string, body: string) {
  const url = URL.createObjectURL(new Blob([body], { type: "application/octet-stream" }));
  const a = document.createElement("a");
  a.href = url;
  a.download = name;
  a.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

export default function App() {
  return (
    <main className="min-h-screen bg-stone-950 px-6 py-12 text-stone-200">
      <div className="mx-auto max-w-xl">
        <h1 className="text-3xl font-bold text-amber-200">Ozymandian M0 validation kit</h1>
        <p className="mt-3 text-stone-400">
          Nothing has been tested in Roblox Studio or on a phone. Every M0 criterion is unverified.
        </p>

        <ul className="mt-8 space-y-3">
          {files.map((f) => (
            <li key={f.name}>
              <button
                type="button"
                onClick={() => download(f.name, f.body)}
                className="block w-full rounded-lg border border-stone-700 p-4 text-left hover:border-amber-300"
              >
                <span className="font-mono text-amber-200">{f.name}</span>
                <span className="mt-1 block text-sm text-stone-400">{f.note}</span>
              </button>
            </li>
          ))}
        </ul>

        <h2 className="mt-10 text-lg font-semibold">Apply the changes</h2>
        <p className="mt-3 text-stone-400">From the repo root:</p>
        <pre className="mt-2 overflow-x-auto rounded-lg bg-stone-900 p-4 text-sm">
          git apply --whitespace=nowarn m0-validation.patch
        </pre>
      </div>
    </main>
  );
}
