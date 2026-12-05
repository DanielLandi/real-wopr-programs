import type { Metadata } from "next";
import "@real-wopr/crt-kit/src/terminal-font.css";
import "./globals.css";

export const metadata: Metadata = {
  title: "NORAD",
  description: "real-wopr — the war room: the wall, the operator, the W.O.P.R. and David's line, live",
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
