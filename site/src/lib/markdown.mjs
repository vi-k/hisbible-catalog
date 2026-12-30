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

export const titleOf = (text) => /^# (.*)$/m.exec(text)[1];
