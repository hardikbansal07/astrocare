// Vercel Serverless Function: /api/geocoding.js
// Proxies city search requests to Open-Meteo geocoding API
// This bypasses CORS restrictions on Flutter Web since the request
// originates from our own Vercel domain, not the browser directly.

export default async function handler(req, res) {
  // Allow all origins (this is a public geocoding endpoint with no sensitive data)
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');

  if (req.method === 'OPTIONS') {
    return res.status(200).end();
  }

  const { query } = req.query;

  if (!query || query.trim().length === 0) {
    return res.status(200).json([]);
  }

  try {
    const url = `https://geocoding-api.open-meteo.com/v1/search?name=${encodeURIComponent(query)}&count=5&language=en&format=json`;

    const response = await fetch(url, {
      headers: {
        'User-Agent': 'AstroCare-App/1.0',
      },
    });

    if (!response.ok) {
      return res.status(200).json([]);
    }

    const data = await response.json();
    return res.status(200).json(data.results || []);
  } catch (error) {
    console.error('Geocoding proxy error:', error);
    return res.status(200).json([]);
  }
}
