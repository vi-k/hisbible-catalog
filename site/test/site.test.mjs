// Проверки собранного сайта: `npm run build && npm test`. Читают `dist/`,
// как его увидит браузер.
import assert from 'node:assert/strict';
import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { join, relative } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';
import { marked } from 'marked';
import { parse } from 'node-html-parser';
import { catalogNumbers, formatNumber } from '../src/lib/numbers.mjs';

const here = (path) => fileURLToPath(new URL(path, import.meta.url));
const read = (path) => readFileSync(here(path), 'utf8');
const json = (path) => JSON.parse(read(path));

const { site, base: configured } = json('../site.json');
const base = process.env.SITE_BASE ?? configured;
const app = json('../src/data/app.json');
const store = app.platforms.find(({ id }) => id === 'iphone').url;
const dist = here('../dist');

const LANGS = ['en', 'ru'];
const SLUGS = [
  '',
  'interlinear',
  'commentaries',
  'parallel',
  'own-files',
  'offline',
  'install',
  'whats-new',
  'support',
  'privacy',
];
const pathOf = (lang, slug) =>
  base + [lang === 'ru' ? 'ru/' : '', slug && `${slug}/`].join('');

const fileOf = (path) => {
  assert.ok(path.startsWith(base), `${path} мимо ${base}`);
  const file = path.slice(base.length);
  return join(dist, file === '' || file.endsWith('/') ? `${file}index.html` : file);
};

const pages = LANGS.flatMap((lang) =>
  SLUGS.map((slug) => {
    const path = pathOf(lang, slug);
    return { lang, slug, path, html: parse(readFileSync(fileOf(path), 'utf8')) };
  }),
);
const lost = { path: '404', html: parse(readFileSync(join(dist, '404.html'), 'utf8')) };
const plain = (html) => parse(html).textContent.replace(/\s+/g, ' ').trim();
const meta = (html, key) =>
  html.querySelector(`meta[name="${key}"], meta[property="${key}"]`)?.getAttribute('content');

test('страниц ровно столько, сколько задумано', () => {
  // Файлы подтверждения прав поисковиков лежат в public/ и страницами не считаются.
  const own = new Set(readdirSync(here('../public')));
  const found = readdirSync(dist, { recursive: true })
    .filter((file) => file.endsWith('.html') && !own.has(file))
    .sort();
  const wanted = [...pages.map(({ path }) => relative(dist, fileOf(path))), '404.html'].sort();
  assert.deepEqual(found, wanted);
});

for (const { lang, slug, path, html } of pages) {
  test(`${path}: заголовки, описание и пара на другом языке`, () => {
    assert.equal(html.querySelector('html').getAttribute('lang'), lang);
    assert.ok(html.querySelector('title').textContent.length <= 90);
    const description = meta(html, 'description');
    assert.ok(description.length >= 50 && description.length <= 200, `${description.length}`);
    assert.equal(html.querySelectorAll('h1').length, 1);

    const link = (query) => html.querySelector(query)?.getAttribute('href');
    assert.equal(link('link[rel=canonical]'), site + path);
    assert.equal(link('link[hreflang=en]'), site + pathOf('en', slug));
    assert.equal(link('link[hreflang=ru]'), site + pathOf('ru', slug));
    assert.equal(link('link[hreflang=x-default]'), site + pathOf('en', slug));
    const other = lang === 'en' ? 'ru' : 'en';
    assert.equal(link(`header a[hreflang=${other}]`), pathOf(other, slug));

    assert.equal(meta(html, 'og:url'), site + path);
    assert.ok(existsSync(fileOf(new URL(meta(html, 'og:image')).pathname)));
  });

  test(`${path}: до установки одно нажатие`, () => {
    assert.equal(meta(html, 'apple-itunes-app'), `app-id=${app.appStoreId}`);
    assert.ok(html.querySelectorAll('main a').some((a) => a.getAttribute('href') === store));
  });
}

for (const { path, html } of [...pages, lost]) {
  test(`${path}: ссылки живы, чужого и скриптов нет`, () => {
    for (const a of html.querySelectorAll('a')) {
      const href = a.getAttribute('href');
      if (/^(https:|mailto:)/.test(href)) continue;
      if (href.startsWith('#')) {
        assert.ok(html.getElementById(href.slice(1)), href);
        continue;
      }
      assert.ok(existsSync(fileOf(href)), href);
    }

    const loaded = [
      ...html.querySelectorAll('[src]').map((e) => e.getAttribute('src')),
      ...html
        .querySelectorAll('[srcset]')
        .flatMap((e) => e.getAttribute('srcset').split(',').map((part) => part.trim().split(' ')[0])),
      ...html
        .querySelectorAll('link[rel=stylesheet], link[rel=icon], link[rel=apple-touch-icon], link[rel=preload]')
        .map((e) => e.getAttribute('href')),
    ];
    assert.ok(loaded.length > 0);
    for (const url of loaded) assert.ok(existsSync(fileOf(url)), url);

    for (const script of html.querySelectorAll('script')) {
      assert.equal(script.getAttribute('type'), 'application/ld+json');
      JSON.parse(script.textContent);
    }
    assert.equal(html.querySelectorAll('iframe, object, embed, form').length, 0);
    for (const image of html.querySelectorAll('img')) assert.ok(image.getAttribute('alt'));
  });
}

test('стили не ходят на чужие адреса', () => {
  const folder = join(dist, '_astro');
  for (const file of readdirSync(folder).filter((name) => name.endsWith('.css'))) {
    for (const [, url] of readFileSync(join(folder, file), 'utf8').matchAll(/url\(["']?([^"')]+)/g)) {
      assert.ok(url.startsWith('data:') || existsSync(fileOf(url)), url);
    }
  }
});

for (const [slug, file] of [
  ['privacy', 'PRIVACY'],
  ['support', 'SUPPORT'],
]) {
  test(`${slug}: текст тот же, что в корне репозитория`, () => {
    for (const lang of LANGS) {
      const source = read(`../../${file}${lang === 'ru' ? '.ru' : ''}.md`);
      const [title, ...rest] = source.split('\n');
      const { html } = pages.find((page) => page.lang === lang && page.slug === slug);
      assert.equal(html.querySelector('h1').textContent, title.replace('# ', ''));
      const shown = plain(html.querySelector('.prose').innerHTML);
      const wanted = plain(marked.parse(rest.join('\n')));
      assert.ok(shown.startsWith(wanted));
      const tail = shown.slice(wanted.length);
      assert.equal(tail !== '', slug === 'privacy');
      // Ссылки между документами ведут на страницы сайта, а не на файлы.
      assert.doesNotMatch(html.querySelector('.prose').innerHTML, /href="[A-Z]+[^"]*\.md"/);
    }
  });
}

test('числа каталога верны', () => {
  const index = json('../../index/index.json');
  const { translations, languages } = catalogNumbers(index);
  const bibles = index.modules.filter(({ type }) => type === 'bible');
  assert.ok(bibles.length > translations && bibles.length <= translations + 100);
  const real = new Set(bibles.map(({ language }) => language)).size;
  assert.ok(Math.abs(real - languages) <= 50);
  for (const { lang, html } of pages.filter(({ slug }) => slug === '' || slug === 'offline')) {
    const text = html.querySelector('main').textContent;
    assert.ok(text.includes(formatNumber(lang, translations)));
    assert.ok(text.includes(formatNumber(lang, languages)));
  }
  // Число, вписанное в текст руками, не обновится вместе с каталогом.
  const texts = readdirSync(here('../src/content'), { recursive: true })
    .filter((file) => /(pages|home).*\.(md|json)$/.test(file))
    .map((file) => read(`../src/content/${file}`));
  for (const text of texts) assert.doesNotMatch(text, /\b\d[ ,]?\d{3}\b/);
});

test('версия в App Store — последняя в «Что нового»', () => {
  for (const { html } of pages.filter(({ slug }) => slug === 'whats-new')) {
    assert.match(html.querySelector('.prose h2').textContent, new RegExp(` ${app.version}$`));
  }
});

test('карта сайта — все страницы, robots.txt ведёт к ней', () => {
  const map = readFileSync(join(dist, 'sitemap.xml'), 'utf8');
  const found = [...map.matchAll(/<loc>([^<]+)<\/loc>/g)].map(([, url]) => url).sort();
  assert.deepEqual(found, pages.map(({ path }) => site + path).sort());
  const robots = readFileSync(join(dist, 'robots.txt'), 'utf8');
  assert.ok(robots.includes(`Sitemap: ${site}${base}sitemap.xml`));
});

test('страницу 404 поисковики не берут', () => {
  assert.equal(meta(lost.html, 'robots'), 'noindex');
});
