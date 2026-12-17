"use client";

import { useEffect, type ReactNode } from "react";

import "./neon.css";
import "./utilities.css";

import { ThemeProvider } from "@/components/ui/ThemeProvider";

/**
 * Wraps every Elyx code-component render the way src/app/layout.tsx does:
 * Neon Network theme CSS, dark-first `data-theme`, and ThemeProvider.
 * `colorScheme` follows the document appearance (project base is dark).
 */
export function RenderRoot({
  children,
  colorScheme,
}: {
  children: ReactNode;
  colorScheme: "light" | "dark";
}) {
  useEffect(() => {
    const root = document.documentElement;
    root.setAttribute("data-theme", colorScheme);
    root.setAttribute("data-theme-pref", colorScheme);
    root.style.colorScheme = colorScheme;
  }, [colorScheme]);

  return <ThemeProvider>{children}</ThemeProvider>;
}
