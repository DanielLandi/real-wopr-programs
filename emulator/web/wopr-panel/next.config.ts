import type { NextConfig } from "next";

// Static export served under /panel by the VPS reverse proxy (deployment.md D1/D3).
// trailingSlash: two routes (/, /inside) exported as directory indexes.
const nextConfig: NextConfig = {
  output: "export",
  basePath: "/panel",
  trailingSlash: true,
  transpilePackages: ["@real-wopr/crt-kit"],
};

export default nextConfig;
