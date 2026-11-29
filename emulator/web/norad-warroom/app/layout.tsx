import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "NORAD",
  description: "real-wopr — the war room wall (now at /bigboard)",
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
