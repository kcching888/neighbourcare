/**
 * NeighbourCare - 511 Alberta CORS Proxy & Cache (Cloudflare Worker)
 *
 * Proxies both 511 Alberta events and winter road conditions with CORS headers
 * and a 5-minute edge cache, while keeping your API key secret on the server.
 *
 * Setup (free tier, ~2 minutes):
 * 1. In Cloudflare Dashboard -> Workers & Pages -> Create -> Worker.
 * 2. Paste this code and click Deploy.
 * 3. Settings -> Variables and Secrets -> Add secret:
 *      Name:  ALBERTA_511_API_KEY
 *      Value: <your 511 Alberta API key>
 * 4. Copy your worker URL (e.g. https://nbcare-511-proxy.yourname.workers.dev)
 *    into neighbourcare/env.json:
 *      "ALBERTA_511_PROXY_URL": "https://nbcare-511-proxy.yourname.workers.dev/?type=event",
 *      "ALBERTA_511_WINTER_ROADS_PROXY_URL": "https://nbcare-511-proxy.yourname.workers.dev/?type=winterroads"
 * 5. Stop and re-run the web app with .\run_web.ps1
 */

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type',
};

export default {
  async fetch(request, env, ctx) {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    const apiKey = (env.ALBERTA_511_API_KEY || '').trim();
    if (!apiKey) {
      return new Response(
        JSON.stringify({ error: 'Missing ALBERTA_511_API_KEY secret' }),
        {
          status: 500,
          headers: { ...CORS_HEADERS, 'Content-Type': 'application/json' },
        },
      );
    }

    const url = new URL(request.url);
    const type = url.searchParams.get('type') === 'event'
      ? 'event'
      : 'winterroads';

    const upstreamUrl = `https://511.alberta.ca/api/v2/get/${type}?key=${encodeURIComponent(apiKey)}&format=json`;

    const cache = caches.default;
    const cacheKey = new Request(url.toString(), { method: 'GET' });
    const cached = await cache.match(cacheKey);
    if (cached) {
      return cached;
    }

    const upstream = await fetch(upstreamUrl, {
      headers: { Accept: 'application/json' },
    });

    const body = await upstream.text();
    const response = new Response(body, {
      status: upstream.status,
      headers: {
        ...CORS_HEADERS,
        'Content-Type': 'application/json',
        'Cache-Control': 'public, max-age=300',
      },
    });

    if (upstream.ok) {
      ctx.waitUntil(cache.put(cacheKey, response.clone()));
    }

    return response;
  },
};
