import { absolute, asset } from '../lib/site.mjs';

export const GET = () =>
  new Response(`User-agent: *\nAllow: /\n\nSitemap: ${absolute(asset('sitemap.xml'))}\n`);
