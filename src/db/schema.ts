import { integer, pgTable, serial, text, timestamp, varchar } from "drizzle-orm/pg-core";

export const playtestReports = pgTable("playtest_reports", {
  id: serial("id").primaryKey(),
  tester: varchar("tester", { length: 60 }).notNull(),
  step: integer("step").notNull(),
  outcome: varchar("outcome", { length: 8 }).notNull(),
  notes: text("notes").notNull().default(""),
  createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
});
