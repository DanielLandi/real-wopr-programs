import type { Metadata } from "next";
import "./inside.css";

export const metadata: Metadata = {
  title: "W.O.P.R., inside",
  description: "The W.O.P.R. taken apart: a fun fictional exercise",
};

export default function InsideLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return children;
}
