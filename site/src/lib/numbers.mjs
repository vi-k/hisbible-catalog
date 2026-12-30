// Числа каталога для текстов. «Больше N переводов» — N ниже настоящего числа,
// до сотни; «около N языков» — ближайшая сотня. Точные числа меняет каждая
// сборка каталога, а эти остаются верными.

export function catalogNumbers(index) {
  const bibles = index.modules.filter((module) => module.type === 'bible');
  const languages = new Set(bibles.map((module) => module.language)).size;
  return {
    translations: Math.floor((bibles.length - 1) / 100) * 100,
    languages: Math.round(languages / 100) * 100,
  };
}

// В русском тексте четырёхзначное число пишут слитно, в английском — с запятой.
export const formatNumber = (lang, value) =>
  lang === 'en'
    ? value.toLocaleString('en-US')
    : value.toLocaleString('ru-RU', { useGrouping: value >= 10000 });
