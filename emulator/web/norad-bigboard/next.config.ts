import { existsSync } from "node:fs";
import type { NextConfig } from "next";

// Static export served under /bigboard by the VPS reverse proxy (deployment.md D1/D3).
// trailingSlash: multi-route export (/, /tracks) as directory indexes.
const nextConfig: NextConfig = {
  output: "export",
  basePath: "/bigboard",
  trailingSlash: true,
  transpilePackages: ["@real-wopr/crt-kit"],
  // The room in front of the wall is a photograph when public/plates/room.webp
  // exists at build time, and is drawn in code when it does not (README.md).
  env: { NEXT_PUBLIC_ROOM_PLATE: existsSync("public/plates/room.webp") ? "room" : "" },
};

export default nextConfig;
