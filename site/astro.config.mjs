import { readFileSync } from 'node:fs';
import { defineConfig } from 'astro/config';

const read = (path) => JSON.parse(readFileSync(new URL(path, import.meta.url)));
const { site, base } = read('./site.json');

export default defineConfig({
  site,
  // Проверка чужого адреса: SITE_BASE=/x/ npm run build.
  base: process.env.SITE_BASE ?? base,
  trailingSlash: 'always',
  build: { format: 'directory' },
  devToolbar: { enabled: false },
});
