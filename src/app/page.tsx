import { desc } from "drizzle-orm";
import { db } from "@/db";
import { playtestReports } from "@/db/schema";
import { checksRun, controls, downloads, features, playtestSteps } from "./release";
import { ReportForm } from "./report-form";

export const dynamic = "force-dynamic";

const heading = "font-serif text-2xl text-amber-200";
const card = "rounded-2xl border border-amber-200/15 bg-white/[0.03] p-5";

export default async function HomePage() {
  const reports = await db.select().from(playtestReports).orderBy(desc(playtestReports.id)).limit(12);

  return (
    <main className="mx-auto max-w-5xl px-5 py-12 sm:py-16">
      <header>
        <p className="text-sm uppercase tracking-[0.25em] text-amber-400">Phases 4 and 5</p>
        <h1 className="mt-3 font-serif text-5xl text-amber-50 sm:text-7xl">Ozymandian</h1>
        <p className="mt-4 max-w-2xl text-lg text-amber-100/75">
          Monoliths, the bloodstain loop, gear and levelling, summons, invasions, anti-cheat and a new HUD,
          built into one Roblox place.
        </p>
        <ul className="mt-6 flex flex-wrap gap-x-8 gap-y-3">
          {checksRun.map(([value, label]) => (
            <li key={label}>
              <span className="font-serif text-3xl text-amber-300">{value}</span>{" "}
              <span className="text-sm text-amber-100/60">{label}</span>
            </li>
          ))}
        </ul>
        <p className="mt-3 max-w-2xl text-sm text-amber-100/60">
          Tested with a mock engine, not yet in Roblox Studio. Multiplayer works within one server;
          cross-server matchmaking is not included.
        </p>
      </header>

      <section className="mt-10 grid gap-4 md:grid-cols-3" aria-label="Downloads">
        {downloads.map((item, index) => (
          <a
            key={item.href}
            href={item.href}
            download={item.file}
            className={`rounded-2xl p-5 transition ${
              index === 0
                ? "bg-amber-400 text-stone-950 hover:bg-amber-300"
                : "border border-amber-200/25 hover:bg-white/5"
            }`}
          >
            <span className="block font-serif text-xl">↓ {item.title}</span>
            <span className="mt-2 block text-sm opacity-80">{item.detail}</span>
          </a>
        ))}
      </section>

      <section className="mt-14">
        <h2 className={heading}>What’s in this build</h2>
        <div className="mt-4 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          {features.map((feature) => (
            <article key={feature.title} className={card}>
              <h3 className="font-semibold text-amber-100">{feature.title}</h3>
              <p className="mt-2 text-sm text-amber-100/70">{feature.body}</p>
            </article>
          ))}
        </div>
        <dl className="mt-6 grid gap-x-8 gap-y-2 text-sm sm:grid-cols-2">
          {controls.map(([key, use]) => (
            <div key={key} className="flex justify-between border-b border-amber-200/10 py-1">
              <dt className="font-mono text-amber-300">{key}</dt>
              <dd className="text-amber-100/70">{use}</dd>
            </div>
          ))}
        </dl>
      </section>

      <section className="mt-14 grid gap-8 lg:grid-cols-2">
        <div>
          <h2 className={heading}>Studio playtest</h2>
          <p className="mt-2 text-sm text-amber-100/60">Log what passes and fails when you try it.</p>
          <div className="mt-4">
            <ReportForm />
          </div>
        </div>
        <div>
          <h2 className={heading}>Recent reports</h2>
          {reports.length === 0 ? (
            <p className="mt-4 text-sm text-amber-100/60">No reports yet.</p>
          ) : (
            <ul className="mt-4 grid gap-3">
              {reports.map((report) => (
                <li key={report.id} className={card}>
                  <p className="text-sm">
                    <span className={report.outcome === "pass" ? "text-emerald-300" : "text-red-300"}>
                      {report.outcome.toUpperCase()}
                    </span>{" "}
                    · step {report.step + 1} · {report.tester}
                  </p>
                  <p className="mt-1 text-xs text-amber-100/50">{playtestSteps[report.step]}</p>
                  {report.notes && <p className="mt-2 break-words text-sm text-amber-100/80">{report.notes}</p>}
                </li>
              ))}
            </ul>
          )}
        </div>
      </section>
    </main>
  );
}
