import { absolute, href, LANGS, PAGES } from '../lib/site.mjs';

export function GET() {
  const urls = PAGES.flatMap(({ slug }) =>
    LANGS.map((lang) => {
      const pairs = LANGS.map(
        (other) =>
          `<xhtml:link rel="alternate" hreflang="${other}" href="${absolute(href(other, slug))}"/>`,
      );
      return `<url><loc>${absolute(href(lang, slug))}</loc>${pairs.join('')}</url>`;
    }),
  );
  return new Response(
    `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">\n${urls.join('\n')}\n</urlset>\n`,
    { headers: { 'Content-Type': 'application/xml' } },
  );
}
