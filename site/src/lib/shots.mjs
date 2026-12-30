// Снимки приложения: `src/assets/shots/<язык>/<имя>.webp`, 900 px шириной.
const files = import.meta.glob('../assets/shots/*/*.webp', { eager: true, import: 'default' });

export function shotOf(lang, name) {
  const file = files[`../assets/shots/${lang}/${name}.webp`];
  if (!file) throw new Error(`Нет снимка ${lang}/${name}`);
  return file;
}
