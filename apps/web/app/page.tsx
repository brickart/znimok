import { Ai } from "@/components/marketing/ai";
import { BottomCta } from "@/components/marketing/bottom-cta";
import { Features } from "@/components/marketing/features";
import { Footer } from "@/components/marketing/footer";
import { Hero } from "@/components/marketing/hero";
import { Marquee } from "@/components/marketing/marquee";
import { Nav } from "@/components/marketing/nav";
import { Pricing } from "@/components/marketing/pricing";
import { Privacy } from "@/components/marketing/privacy";
import { Roadmap } from "@/components/marketing/roadmap";

export default function Home() {
  return (
    <>
      <Nav />
      <Hero />
      <Marquee />
      <Features />
      <Privacy />
      <Ai />
      <Roadmap />
      <Pricing />
      <BottomCta />
      <Footer />
    </>
  );
}
