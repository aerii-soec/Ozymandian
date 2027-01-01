import type { Metadata } from "next";
import type { ReactNode } from "react";
import "./globals.css";

export const metadata: Metadata = {
  title: "Ozymandian · Phase 4 and 5 build",
  description: "Download the Ozymandian Roblox place and log Studio playtest results.",
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="en">
      <body className="min-h-screen bg-[radial-gradient(ellipse_at_top,#3a2716,#15100b_60%)] bg-fixed text-amber-50 antialiased">
        {children}
      </body>
    </html>
  );
}
