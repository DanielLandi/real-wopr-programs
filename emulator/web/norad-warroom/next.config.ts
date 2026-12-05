import type { NextConfig } from "next";

// Static export served under /warroom by the VPS reverse proxy (deployment.md D1/D3).
const nextConfig: NextConfig = {
  output: "export",
  basePath: "/warroom",
  // /warroom/lines/ is a folder with an index, so it opens with or without
  // the slash on any static host.
  trailingSlash: true,
  transpilePackages: ["@real-wopr/crt-kit"],
};

export default nextConfig;
