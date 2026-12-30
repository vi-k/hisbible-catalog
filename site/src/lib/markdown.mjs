import { Marked } from 'marked';
import { href } from './site.mjs';
import { numbers } from './catalog.mjs';
import { formatNumber } from './numbers.mjs';

// Файлы корня репозитория ссылаются друг на друга, как их видно на GitHub.
const DOCUMENTS = {
  'PRIVACY.md': ['en', 'privacy'],
  'PRIVACY.ru.md': ['ru', 'privacy'],
  'SUPPORT.md': ['en', 'support'],
  'SUPPORT.ru.md': ['ru', 'support'],
};

/** Подставляет числа каталога: `{translations}`, `{languages}`. */
export const fill = (lang, text) =>
  text.replace(/\{(\w+)\}/g, (_, name) => {
    if (!(name in numbers)) throw new Error(`Нет числа {${name}}`);
    return formatNumber(lang, numbers[name]);
  });

/** `page:install` — страница того же языка. */
function target(lang, link) {
  if (link.startsWith('page:')) return href(lang, link.slice(5));
  if (link in DOCUMENTS) return href(...DOCUMENTS[link]);
  return link;
}

/** HTML из Markdown. `skipTitle` убирает `#`: заголовок рисует страница. */
export function render(lang, text, { skipTitle = false } = {}) {
  const marked = new Marked({
    walkTokens(token) {
      if (token.type === 'link') token.href = target(lang, token.href);
    },
  });
  return marked.parse(skipTitle ? text.replace(/^# .*\n/, '') : text);
}

/** Делит HTML страницы на разделы по `<h2>` и раздаёт им снимки. */
export function sections(html, shots) {
  const parts = html.split(/(?=<h2>)/).map((part) => ({ html: part, shots: [] }));
  for (const shot of shots) {
    const heading = `<h2>${new Marked().parseInline(shot.under)}</h2>`;
    const part = parts.find(({ html }) => html.startsWith(heading));
    if (!part) throw new Error(`Нет раздела «${shot.under}» для снимка ${shot.name}`);
    part.shots.push(shot);
  }
  return parts;
}

export const titleOf = (text) => /^# (.*)$/m.exec(text)[1];
