import { useMemo, useState } from "react";
import place from "../ozymandian/build/Ozymandian.rbxlx?raw";
import readme from "../ozymandian/README.md?raw";
import project from "../ozymandian/default.project.json?raw";
import { highlight } from "./highlight";

const modules = import.meta.glob("../ozymandian/{src,tests}/**/*.{luau,py}", {
  query: "?raw",
  import: "default",
  eager: true,
}) as Record<string, string>;

const files: Record<string, string> = {
  "README.md": readme,
  "default.project.json": project,
  ...Object.fromEntries(Object.entries(modules).map(([path, code]) => [path.replace("../ozymandian/", ""), code])),
};

const groups: { title: string; prefix: string }[] = [
  { title: "Server", prefix: "src/server/" },
  { title: "Client", prefix: "src/client/" },
  { title: "Shared", prefix: "src/shared/" },
  { title: "Tests", prefix: "tests/" },
];

const systems = [
  ["State machine", "src/shared/Combat/CharacterStateMachine.luau", "Three-hit combo, chargeable heavy, roll i-frames, parry into block, poise, input buffer."],
  ["Hit registration", "src/shared/Combat/HitboxService.luau", "Swept spatial queries on the server, blade blockcasts for prediction, one hit per swing."],
  ["The Colossus", "src/server/Services/BossAIService.luau", "Telegraphed attacks, posture break, second phase, pathfinding, reset and respawn."],
  ["VFX and audio", "src/client/Controllers/CombatVFXController.luau", "Highlights, sparks, ground warnings, shockwave, spring camera shake, library sounds."],
  ["Network", "src/shared/Network/NetworkBridge.luau", "CombatAction, HitReplicate, StateSync and BossStateSync."],
  ["HUD", "src/client/Controllers/HudController.luau", "Health, stamina, posture, boss bar and floating damage numbers."],
];

function download(name: string, content: string) {
  const url = URL.createObjectURL(new Blob([content], { type: "application/octet-stream" }));
  const link = document.createElement("a");
  link.href = url;
  link.download = name;
  link.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

export default function App() {
  const [selected, setSelected] = useState("src/shared/Combat/CharacterStateMachine.luau");
  const [copied, setCopied] = useState<"" | "ok" | "fail">("");
  const code = files[selected] ?? "";
  const html = useMemo(() => highlight(code), [code]);
  const lineCount = code.trimEnd().split("\n").length;

  function open(path: string) {
    setSelected(path);
    setCopied("");
    document.getElementById("source")?.scrollIntoView({ behavior: "smooth" });
  }

  function copy() {
    navigator.clipboard
      .writeText(code)
      .then(() => setCopied("ok"))
      .catch(() => setCopied("fail"));
  }

  return (
    <div className="min-h-screen bg-[#100d0a] text-[#d9ccb0]">
      <header className="mx-auto max-w-6xl px-5 pt-14 pb-10">
        <h1 className="font-serif text-5xl tracking-wide text-[#f0dcaa] sm:text-6xl">Ozymandian</h1>
        <p className="mt-4 max-w-2xl text-lg leading-relaxed text-[#b7a98d]">
          The combat slice, continued from your FIX place: a rebuilt combat core and an encounter with Ozymandias, the
          Colossus. Open the place in Roblox Studio and press Play.
        </p>
        <div className="mt-7 flex flex-wrap gap-3">
          <button
            onClick={() => download("Ozymandian.rbxlx", place)}
            className="cursor-pointer bg-[#c9a25a] px-6 py-3 font-semibold text-[#1a130a] hover:bg-[#e0bb74]"
          >
            Download Ozymandian.rbxlx
          </button>
          <button onClick={() => open("README.md")} className="cursor-pointer border border-[#6d5a3a] px-6 py-3 hover:bg-[#1d1812]">
            Controls and playtest checklist
          </button>
        </div>
        <p className="mt-5 max-w-2xl text-sm leading-relaxed text-[#8f836c]">
          Checked outside Studio: strict type analysis against Roblox API definitions, rule tests, and client and server
          scripts run on a mock engine. It has not been playtested in Roblox, so feel, physics and replication still need
          your run.
        </p>
      </header>

      <section className="mx-auto grid max-w-6xl gap-x-10 gap-y-6 px-5 pb-12 sm:grid-cols-2 lg:grid-cols-3">
        {systems.map(([title, path, text]) => (
          <button key={title} onClick={() => open(path)} className="group cursor-pointer border-t border-[#3a3022] pt-4 text-left">
            <h2 className="font-serif text-xl text-[#f0dcaa] group-hover:underline">{title}</h2>
            <p className="mt-1 text-sm leading-relaxed text-[#a2957b]">{text}</p>
          </button>
        ))}
      </section>

      <section id="source" className="mx-auto max-w-6xl px-5 pb-16">
        <div className="grid border border-[#3a3022] md:grid-cols-[250px_minmax(0,1fr)]">
          <nav className="max-h-56 overflow-auto border-b border-[#3a3022] bg-[#15110d] p-3 text-sm md:max-h-[75vh] md:border-r md:border-b-0">
            {["README.md", "default.project.json"].map((path) => (
              <FileButton key={path} label={path} active={selected === path} onClick={() => { setSelected(path); setCopied(""); }} />
            ))}
            {groups.map((group) => (
              <div key={group.prefix} className="mt-4">
                <div className="px-2 pb-1 font-serif text-[#c9a25a]">{group.title}</div>
                {Object.keys(files)
                  .filter((path) => path.startsWith(group.prefix))
                  .sort()
                  .map((path) => (
                    <FileButton
                      key={path}
                      label={path.slice(group.prefix.length)}
                      active={selected === path}
                      onClick={() => { setSelected(path); setCopied(""); }}
                    />
                  ))}
              </div>
            ))}
          </nav>
          <div className="min-w-0 bg-[#0c0a08]">
            <div className="flex flex-wrap items-center justify-between gap-2 border-b border-[#3a3022] px-4 py-2 text-sm">
              <span className="break-all text-[#b7a98d]">
                {selected} · {lineCount} lines
              </span>
              <span className="flex gap-4">
                <button onClick={copy} className="cursor-pointer text-[#c9a25a] hover:underline">
                  {copied === "ok" ? "Copied" : copied === "fail" ? "Copy blocked — use Download" : "Copy"}
                </button>
                <button
                  onClick={() => download(selected.split("/").pop() ?? selected, code)}
                  className="cursor-pointer text-[#c9a25a] hover:underline"
                >
                  Download
                </button>
              </span>
            </div>
            <pre className="h-[75vh] overflow-auto p-4 font-mono text-[12.5px] leading-relaxed [tab-size:4]">
              <code dangerouslySetInnerHTML={{ __html: html }} />
            </pre>
          </div>
        </div>
      </section>
    </div>
  );
}

function FileButton({ label, active, onClick }: { label: string; active: boolean; onClick: () => void }) {
  return (
    <button
      onClick={onClick}
      className={`block w-full cursor-pointer truncate px-2 py-1 text-left ${active ? "bg-[#2c2316] text-[#f0dcaa]" : "text-[#a2957b] hover:text-[#f0dcaa]"}`}
      title={label}
    >
      {label}
    </button>
  );
}
