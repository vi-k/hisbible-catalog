// Языки, страницы и адреса сайта. Всё, что знает адреса, берёт их отсюда:
// меню, пары языков, карта сайта.

export const LANGS = ['en', 'ru'];
export const DEFAULT_LANG = 'en';

/** Страницы по порядку. `kind` — кто её рисует, `slug` — папка в адресе. */
export const PAGES = [
  { slug: '', kind: 'home' },
  { slug: 'interlinear', kind: 'topic' },
  { slug: 'commentaries', kind: 'topic' },
  { slug: 'parallel', kind: 'topic' },
  { slug: 'own-files', kind: 'topic' },
  { slug: 'offline', kind: 'topic' },
  { slug: 'install', kind: 'install' },
  { slug: 'whats-new', kind: 'releases' },
  { slug: 'support', kind: 'document', file: 'SUPPORT' },
  { slug: 'privacy', kind: 'document', file: 'PRIVACY' },
];

const base = import.meta.env.BASE_URL.replace(/\/*$/, '/');

/** Путь файла сайта: `asset('badges/x.svg')`. */
export const asset = (path) => base + path;

/** Путь страницы на языке: английский в корне, русский под `ru/`. */
export const pathOf = (lang, slug) =>
  [lang === DEFAULT_LANG ? '' : lang, slug].filter(Boolean).join('/');

export const href = (lang, slug) => {
  const path = pathOf(lang, slug);
  return path ? `${base}${path}/` : base;
};

/** Полный адрес для поисковиков. */
export const absolute = (path) => new URL(path, import.meta.env.SITE).href;

export const otherLang = (lang) => LANGS.find((other) => other !== lang);
