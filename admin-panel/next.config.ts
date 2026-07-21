import type { NextConfig } from "next";

const TARGET_API = process.env.NEXT_PUBLIC_API_URL || 'https://astrocare-backend-aza4a6hab4hpgtfx.centralindia-01.azurewebsites.net/api/v1';

const nextConfig: NextConfig = {
  async rewrites() {
    return [
      {
        source: '/api/v1/:path*',
        destination: `${TARGET_API}/:path*`,
      },
    ];
  },
};

export default nextConfig;
