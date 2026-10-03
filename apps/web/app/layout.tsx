import type { Metadata } from "next";
import { IBM_Plex_Mono, Playpen_Sans, Space_Grotesk } from "next/font/google";
import "./globals.css";

const spaceGrotesk = Space_Grotesk({
  variable: "--font-grotesk",
  subsets: ["latin"],
});

const playpenSans = Playpen_Sans({
  variable: "--font-playpen",
  subsets: ["latin", "cyrillic"],
});

const plexMono = IBM_Plex_Mono({
  variable: "--font-plex-mono",
  subsets: ["latin"],
  weight: ["400", "500", "600"],
});

export const metadata: Metadata = {
  title: "Znymok — Shoot. Scribble. Ship.",
  description:
    "A tiny, fast macOS screenshot tool for people who screenshot for a living. Hotkey → capture → annotate → blur the secret → paste.",
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html
      lang="en"
      className={`${spaceGrotesk.variable} ${playpenSans.variable} ${plexMono.variable}`}
    >
      <body className="min-h-full overflow-x-hidden font-sans antialiased">{children}</body>
    </html>
  );
}
