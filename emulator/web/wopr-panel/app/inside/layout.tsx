import type { Metadata } from "next";
import "./inside.css";

export const metadata: Metadata = {
  title: "W.O.P.R., inside",
  description: "The W.O.P.R. taken apart: a reading of what a machine like it held in 1983",
};

export default function InsideLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return children;
}
