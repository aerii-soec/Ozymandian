"use client";

import { useActionState } from "react";
import { submitReport, type ReportState } from "./actions";
import { playtestSteps } from "./release";

const field =
  "w-full rounded-lg border border-amber-200/20 bg-black/30 px-3 py-2 text-sm text-amber-50 placeholder:text-amber-100/40 focus:border-amber-300 focus:outline-none";

export function ReportForm() {
  const [state, action, pending] = useActionState<ReportState, FormData>(submitReport, {
    ok: true,
    message: "",
  });

  return (
    <form action={action} className="grid gap-3">
      <input name="tester" required maxLength={60} placeholder="Your name" aria-label="Your name" className={field} />
      <select name="step" aria-label="Checklist step" className={field}>
        {playtestSteps.map((step, index) => (
          <option key={step} value={index} className="bg-stone-900">
            {index + 1}. {step}
          </option>
        ))}
      </select>
      <fieldset className="flex gap-5 text-sm">
        <legend className="sr-only">Outcome</legend>
        <label className="flex items-center gap-2">
          <input type="radio" name="outcome" value="pass" defaultChecked /> Passed
        </label>
        <label className="flex items-center gap-2">
          <input type="radio" name="outcome" value="fail" /> Failed
        </label>
      </fieldset>
      <textarea
        name="notes"
        rows={3}
        maxLength={1000}
        placeholder="What happened? Paste any Output errors."
        aria-label="Notes"
        className={field}
      />
      <button
        disabled={pending}
        className="rounded-lg bg-amber-400 px-4 py-2 font-semibold text-stone-950 hover:bg-amber-300 disabled:opacity-60"
      >
        {pending ? "Saving…" : "Save report"}
      </button>
      <p role="status" className={`min-h-5 text-sm ${state.ok ? "text-emerald-300" : "text-red-300"}`}>
        {state.message}
      </p>
    </form>
  );
}
