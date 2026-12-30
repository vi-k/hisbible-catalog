// Политика и поддержка живут в корне репозитория: на них ссылаются магазины
// и приложение. Сайт показывает те же файлы, второй копии нет.
import privacyEn from '../../../PRIVACY.md?raw';
import privacyRu from '../../../PRIVACY.ru.md?raw';
import supportEn from '../../../SUPPORT.md?raw';
import supportRu from '../../../SUPPORT.ru.md?raw';

export const documents = {
  PRIVACY: { en: privacyEn, ru: privacyRu },
  SUPPORT: { en: supportEn, ru: supportRu },
};
