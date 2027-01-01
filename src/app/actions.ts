"use server";

import { revalidatePath } from "next/cache";
import { db } from "@/db";
import { playtestReports } from "@/db/schema";
import { playtestSteps } from "./release";

export type ReportState = { ok: boolean; message: string };

export async function submitReport(_previous: ReportState, form: FormData): Promise<ReportState> {
  const tester = String(form.get("tester") ?? "").trim().slice(0, 60);
  const step = Number(form.get("step"));
  const outcome = String(form.get("outcome"));
  const notes = String(form.get("notes") ?? "").trim().slice(0, 1000);

  if (!tester) return { ok: false, message: "Enter your name." };
  if (!Number.isInteger(step) || step < 0 || step >= playtestSteps.length) {
    return { ok: false, message: "Pick a checklist step." };
  }
  if (outcome !== "pass" && outcome !== "fail") return { ok: false, message: "Choose pass or fail." };
  if (outcome === "fail" && !notes) return { ok: false, message: "Say what went wrong." };

  await db.insert(playtestReports).values({ tester, step, outcome, notes });
  revalidatePath("/");
  return { ok: true, message: "Report saved." };
}
