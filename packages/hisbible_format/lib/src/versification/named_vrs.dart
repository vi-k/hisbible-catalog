// Стихи двух схем, связанные поимённо; тест —
// `test/versification/named_verses_test.dart`.

import 'package:hisbible_format/src/versification/book_schemes.dart';

/// Пары схем и их строки `стих первой = стих второй`, прочитанные по тексту.
///
/// Общий стих иногда вмещает по нескольку стихов с обеих сторон, и какой
/// с каким делит текст, таблицы схем не говорят: `Versification.versesIn`
/// делит его поровну, а стороны делят его как придётся. Стих, названный
/// здесь, берёт у этой пары схем и связи, и место только отсюда; строк о нём
/// должно быть столько, сколько у него связей.
///
/// Первая строка о стихе — его место: тот стих, где начинается его текст.
/// Если там только последние слова, а всё остальное дальше, — следующий.
/// Ключ у пары схем один, в любую сторону: второй, обратный, не прочтут.
/// Строка с `~` — место без связи: вставка Вульгаты, которой на другой стороне
/// нет. Вставка, которая повторяет соседний стих, связана с его парой: Сир 1:19
/// Вульгаты — снова «timenti Dominum bene erit», как 1:13.
const Map<(VerseScheme, VerseScheme), String> namedVrs = {
  (VerseScheme.vul, VerseScheme.rso):
      '$_vulTobit$_vulJudith$_vulWisdom$_vulSirach$_letterVulgate'
      '$_supper$_vulPsalm$_vestments',
  (VerseScheme.vul, VerseScheme.lxx):
      '$_letter$_vulHotSoul$_vulLastWords$_supper$_vulStarts$_vulPsalm'
      '$_nineveh$_jewels',
  (VerseScheme.vul, VerseScheme.org):
      '$_vulGreek$_letter$_vulHotSoul$_holyName$_supper$_vulStarts',
  (VerseScheme.vul, VerseScheme.greek):
      '$_vulTobias$_vulMeal$_letter$_vulCrampon$_vulBrenton$_oil'
      '$_consecration$_jewels',
  (VerseScheme.vul, VerseScheme.eng): '$_vulEnglish$_mercifulLatin$_jewels',
  (VerseScheme.greekalt, VerseScheme.rso):
      '$_douay$_shameSynodal$_farewell$_dutchSynodal$_watch$_fool'
      '$_leave$_sightCrampon',
  (VerseScheme.greekalt, VerseScheme.vul):
      '$_douayLatin$_shameLatin$_lxx2012Latin$_crampon$_dutchLatin'
      '$_lxx2012Law$_sightLatin$_guideHired$_leaveLatin$_widow',
  (VerseScheme.greekalt, VerseScheme.eng): '$_shameKing$_gloom',
  (VerseScheme.greekalt, VerseScheme.lxx): '$_court$_roast$_nineveh$_leaveSoon',
  (VerseScheme.rso, VerseScheme.greek):
      '$_letterSynodal$_surety$_ark$_synodalCrampon$_sightSynodal',
  (VerseScheme.rsc, VerseScheme.rso): '$_watch$_holyNameWycliffe',
  (VerseScheme.greekalt, VerseScheme.org):
      '$_departure$_tears$_roast$_garments$_leaveSoon$_gloomHebrew',
  (VerseScheme.greek, VerseScheme.rsc):
      '$_ashes$_garments$_oilGreek$_daughters$_holyNameCrampon',
  (VerseScheme.vul, VerseScheme.rsc): '$_power$_vulLaw$_vulHuli$_vulWycliffe',
  (VerseScheme.org, VerseScheme.rsc): _power,
  (VerseScheme.lxx, VerseScheme.rsc): '$_power$_ashesCroatian',
  (VerseScheme.greek, VerseScheme.lxx):
      '$_greekLxx$_suretyApart$_shameAlone$_oilGreek$_daughters'
      '$_court',
  (VerseScheme.greek, VerseScheme.eng):
      '$_suretyApart$_shameEnglish$_graveShi$_farewellGreek',
  (VerseScheme.greek, VerseScheme.org):
      '$_suretyApart$_holyName$_shameAlone$_garments$_oilGreek$_daughters'
      '$_blessing',
  (VerseScheme.greek, VerseScheme.greekalt):
      '$_shameSecrets$_blessing$_mealDouay',
  (VerseScheme.org, VerseScheme.rso):
      '$_greekSynodal$_tearsDried$_holyNameSynodal$_synodalStarts',
  (VerseScheme.eng, VerseScheme.org): '$_weeping$_jonathan',
  (VerseScheme.eng, VerseScheme.lxx): _jonathan,
  (VerseScheme.eng, VerseScheme.rsc): '$_jonathanDouay$_captain',
  (VerseScheme.lxx, VerseScheme.rso): '$_slothful$_synodalStarts$_belSynodal',
  (VerseScheme.rsc, VerseScheme.greekalt): _lxx2012Moses,
  (VerseScheme.eng, VerseScheme.rso):
      '$_repentance$_question$_healing$_grave$_burial$_captain'
      '$_merciful',
  (VerseScheme.engalt, VerseScheme.vul): _ownVulgate,
  (VerseScheme.engalt, VerseScheme.rso): _ownSynodal,
  (VerseScheme.engalt, VerseScheme.org):
      '$_ownHebrew$_ownNameApart$_ownFarewell',
  (VerseScheme.engalt, VerseScheme.lxx): _ownSlave,
  (VerseScheme.engalt, VerseScheme.rsc): _ownHuli,
  (VerseScheme.engalt, VerseScheme.greek):
      '$_ownNameAlone$_ownCrampon$_ownSight$_ownLetter$_ownFarewell',
  (VerseScheme.engalt, VerseScheme.greekalt):
      '$_ownDouay$_ownSight$_ownFarewell',
  (VerseScheme.engalt, VerseScheme.engalt2):
      '$_ownWycliffe$_ownCroatian$_ownFarewell',
  (VerseScheme.engalt2, VerseScheme.vul): '$_wycliffeVulgate$_denKingSpeaks',
  (VerseScheme.engalt2, VerseScheme.rso):
      '$_wycliffeSlave$_wycliffeWatch$_croatianSynodal',
  (VerseScheme.engalt2, VerseScheme.org): _wycliffeSlave,
  (VerseScheme.engalt2, VerseScheme.lxx): '$_wycliffeSlave$_nineveh',
  (VerseScheme.engalt2, VerseScheme.rsc): _wycliffeHuli,
  (VerseScheme.engalt2, VerseScheme.greekalt):
      '$_wycliffeCrampon$_denKingSpeaks',
  (VerseScheme.dutch, VerseScheme.eng): _dutchMerciful,
  (VerseScheme.dutch, VerseScheme.vul):
      '$_dutchVulTobit$_dutchFear$_dutchVulJudith$_dutchVulMaccabees'
      '$_dutchVulSirach',
  (VerseScheme.dutch, VerseScheme.rso): _dutchRso,
  (VerseScheme.dutch, VerseScheme.lxx):
      '$_dutchHotSoul$_dutchSnow$_dutchDemon$_dutchReproof$_dutchAngel',
  (VerseScheme.dutch, VerseScheme.org):
      '$_dutchHotSoul$_dutchSnow$_dutchFarewell$_dutchReproof'
      '$_dutchAngel',
  (VerseScheme.dutch, VerseScheme.greek):
      '$_letter$_dutchBrenton$_dutchAngelTokPisin$_dutchEcbatana',
  (VerseScheme.dutch, VerseScheme.greekalt):
      '$_dutchFear$_dutchDemon$_dutchCamels$_dutchLeave$_dutchCovenant'
      '$_dutchAngel$_dutchTurn',
  (VerseScheme.dutch, VerseScheme.engalt):
      '$_dutchFear$_dutchHotSoul$_dutchCovenant$_dutchHidden$_dutchPasses',
  (VerseScheme.dutch, VerseScheme.engalt2): _dutchBlessed,
};

const _vulTobit = '''
TOB 1:1 = TOB 1:1
TOB 1:2 = TOB 1:2
TOB 1:1 = TOB 1:2
TOB 1:3 = TOB 1:3
TOB 3:13 = TOB 3:11
TOB 3:11 = TOB 3:11
TOB 3:24 = TOB 3:16
TOB 3:25 = TOB 3:16-17
TOB 5:9 = TOB 5:7
TOB 5:9 ~ TOB 5:8
TOB 5:10 = TOB 5:9
TOB 6:19 = TOB 6:17-18
TOB 6:22 = TOB 6:18
TOB 7:11 = TOB 7:11
TOB 7:10 = TOB 7:11
TOB 7:14 = TOB 7:11
TOB 8:11 = TOB 8:9
TOB 8:12 = TOB 8:10
TOB 9:1 = TOB 9:1
TOB 9:3 = TOB 9:2
TOB 9:1 = TOB 9:2
TOB 10:11 = TOB 10:11
TOB 10:13 = TOB 10:12
TOB 10:11-12 = TOB 10:12
TOB 11:8 = TOB 11:7
TOB 11:8 = TOB 11:6
TOB 11:14 = TOB 11:11
TOB 11:15 = TOB 11:12
TOB 11:14 = TOB 11:12
TOB 11:17 = TOB 11:13-14
TOB 11:16 = TOB 11:13
TOB 11:19 = TOB 11:14
TOB 13:21 = TOB 13:16
TOB 13:20 ~ TOB 13:16
TOB 13:22 = TOB 13:17-18
TOB 13:23 = TOB 13:18
TOB 14:10-11 = TOB 14:9
TOB 14:12 = TOB 14:10
TOB 14:12-13 = TOB 14:8
TOB 14:11 ~ TOB 14:11
''';

const _vulJudith = '''
JDT 4:15 = JDT 4:13
JDT 8:9 = JDT 8:9-10
JDT 8:10 = JDT 8:11
JDT 9:9-10 = JDT 9:7
JDT 9:6 = JDT 9:7
JDT 9:11 = JDT 9:8
JDT 9:10 = JDT 9:8
JDT 10:20 = JDT 10:23
JDT 10:17 = JDT 10:23
JDT 11:14 = JDT 11:17
JDT 11:15 = JDT 11:18-19
JDT 11:15 = JDT 11:17
JDT 11:16-17 = JDT 11:19
JDT 12:6-7 = JDT 12:7
JDT 12:13-14 = JDT 12:14
JDT 13:10 = JDT 13:8-9
JDT 13:11 = JDT 13:9
JDT 13:12 = JDT 13:10
JDT 13:11 = JDT 13:10
''';

const _vulWisdom = '''
WIS 4:8 = WIS 4:8-9
WIS 4:9 = WIS 4:9
WIS 5:24 = WIS 5:23-24
WIS 6:2 = WIS 6:1
WIS 6:1 ~ WIS 6:1
WIS 6:24 = WIS 6:22-24
WIS 9:18 = WIS 9:18
WIS 9:19 = WIS 9:19
WIS 10:1 = WIS 10:1
WIS 10:2 = WIS 10:1-2
WIS 19:12 = WIS 19:12
WIS 19:13 = WIS 19:13
''';

const _vulSirach = '''
SIR 1:2 = SIR 1:2-3
SIR 1:3 = SIR 1:3
SIR 1:10 = SIR 1:9-10
SIR 1:13 = SIR 1:13
SIR 1:19 = SIR 1:13
SIR 1:14-15 = SIR 1:14
SIR 1:31-32 = SIR 1:25
SIR 1:26 = SIR 1:25
SIR 2:11-12 = SIR 2:10
SIR 2:10 ~ SIR 2:10
SIR 3:28 ~ SIR 3:26
SIR 7:19 = SIR 7:17
SIR 7:19 = SIR 7:19
SIR 7:33 = SIR 7:33
SIR 7:34 = SIR 7:33-34
SIR 7:35 = SIR 7:34
SIR 10:23 = SIR 10:22-23
SIR 11:12-13 = SIR 11:12-13
SIR 13:16-18 = SIR 13:16-18
SIR 15:3 = SIR 15:3-4
SIR 15:4 = SIR 15:4-5
SIR 15:5 = SIR 15:5
SIR 15:16 = SIR 15:15
SIR 15:15 ~ SIR 15:15
SIR 16:20-22 = SIR 16:20-22
SIR 16:22 = SIR 16:21
SIR 17:1-2 = SIR 17:1
SIR 17:2 = SIR 17:3
SIR 17:1 = SIR 17:3
SIR 17:11 = SIR 17:11-12
SIR 17:12 = SIR 17:12
SIR 17:29 = SIR 17:28-29
SIR 19:16 = SIR 19:16-17
SIR 19:17 = SIR 19:17-18
SIR 19:18 = SIR 19:18
SIR 20:1 = SIR 20:1
SIR 20:4 = SIR 20:2-3
SIR 20:17 = SIR 20:16
SIR 20:18 = SIR 20:16-17
SIR 20:19 ~ SIR 20:17
SIR 22:10 = SIR 22:9
SIR 22:11-12 = SIR 22:10
SIR 22:21-22 = SIR 22:19-20
SIR 22:23 = SIR 22:20
SIR 23:27 = SIR 23:26
SIR 23:28 = SIR 23:27-28
SIR 24:14 = SIR 24:10-11
SIR 24:15 = SIR 24:11-12
SIR 25:13-14 = SIR 25:13-14
SIR 25:15 = SIR 25:14
SIR 26:15 = SIR 26:14-15
SIR 26:21 = SIR 26:20-21
SIR 27:26 = SIR 27:25-26
SIR 28:6-7 = SIR 28:6
SIR 28:8-11 = SIR 28:7-10
SIR 28:12 = SIR 28:11-12
SIR 28:25-26 = SIR 28:24-25
SIR 28:28 = SIR 28:27
SIR 28:29 = SIR 28:28-29
SIR 28:28 = SIR 28:29
SIR 29:19 = SIR 29:17
SIR 29:23 = SIR 29:17
SIR 29:20 = SIR 29:18
SIR 29:22 = SIR 29:19
SIR 29:21 ~ SIR 29:19
SIR 29:24-25 = SIR 29:20-21
SIR 30:11-12 = SIR 30:11-12
SIR 31:24 = SIR 31:22
SIR 31:23 = SIR 31:23
SIR 31:32-33 = SIR 31:31-32
SIR 31:35 = SIR 31:32
SIR 31:34 ~ SIR 31:32
SIR 33:20 = SIR 33:19-20
SIR 33:27 = SIR 33:27
SIR 33:28 = SIR 33:27-28
SIR 33:29 = SIR 33:28
SIR 33:31 = SIR 33:31-32
SIR 33:32-33 = SIR 33:33
SIR 34:19 = SIR 34:16
SIR 34:20 = SIR 34:16-17
SIR 35:5 = SIR 35:3
SIR 35:3 = SIR 35:3
SIR 36:18 = SIR 36:17-18
SIR 36:19 = SIR 36:18-19
SIR 37:12-13 = SIR 37:11-12
SIR 37:14 = SIR 37:13-14
SIR 38:7 = SIR 38:7-8
SIR 38:8 = SIR 38:8
SIR 38:28 = SIR 38:27-28
SIR 38:36-37 = SIR 38:37
SIR 38:38 = SIR 38:38
SIR 38:37 = SIR 38:38
SIR 39:18 = SIR 39:17
SIR 39:19 = SIR 39:18-19
SIR 39:20 = SIR 39:19-20
SIR 39:22 = SIR 39:23
SIR 39:26 = SIR 39:27
SIR 39:26 = SIR 39:22
SIR 40:4 = SIR 40:4-5
SIR 40:5 = SIR 40:5
SIR 41:25-26 = SIR 41:25
SIR 41:27 = SIR 41:26-27
SIR 41:26 = SIR 41:26
SIR 41:28 = SIR 41:28
SIR 42:18 = SIR 42:18
SIR 42:19 = SIR 42:18-19
SIR 43:32-33 = SIR 43:32
SIR 43:34 = SIR 43:33
SIR 45:8 = SIR 45:8
SIR 45:9 = SIR 45:8-9
SIR 45:10 = SIR 45:10
SIR 45:11 = SIR 45:11
SIR 45:10 = SIR 45:11
SIR 45:12-13 = SIR 45:12-13
SIR 47:15 = SIR 47:15-16
SIR 47:16 = SIR 47:16-17
SIR 47:17 = SIR 47:17-18
SIR 48:11-12 = SIR 48:11
SIR 48:13 = SIR 48:12-13
SIR 50:14 = SIR 50:14
SIR 50:15 = SIR 50:15-16
SIR 50:14 = SIR 50:15
SIR 50:16-17 = SIR 50:17
''';

// Главы Douay-Rheims, где счёт свой: Иудифь 4 и Сирах 29 — на стих короче,
// чем у Клементины, а Товит 7 в стихах 4–6 отстаёт на один.
const _douay = '''
TOB 7:11 = TOB 7:11
TOB 7:10 = TOB 7:11
TOB 7:14 = TOB 7:11
JDT 4:14 = JDT 4:13
SIR 29:18 = SIR 29:17
SIR 29:22 = SIR 29:17
SIR 29:19 = SIR 29:18
SIR 29:21 = SIR 29:19
SIR 29:20 ~ SIR 29:19
SIR 29:23-24 = SIR 29:20-21
''';

// Те же главы рядом с Клементиной: письмо Елиакима, Иудифь 4:5–6, и «super
// scutum… super lanceam», Сир 29:16–17, у Douay-Rheims — по одному стиху,
// а «Unde estis?» и ответ, Тов 7:3, — по двум. Слова царя, Дан 14:42, есть
// только у Вульгаты и у Crampon, и общего стиха у них нет.
const _douayLatin = '''
TOB 7:3 = TOB 7:3
TOB 7:4 = TOB 7:3
TOB 7:5-6 = TOB 7:4-5
TOB 7:7 = TOB 7:6-7
TOB 7:8-20 = TOB 7:8-20
JDT 4:5 = JDT 4:5-6
JDT 4:6-16 = JDT 4:7-17
SIR 29:16 = SIR 29:16-17
SIR 29:17-34 = SIR 29:18-35
DAN 14:42 = DAN 14:42
''';

// Клементина рядом с греческим счётом хорватского перевода и WEB.
const _vulGreek = '''
TOB 5:27 = TOB 5:22
TOB 5:28 = TOB 5:23
TOB 14:10-11 = TOB 14:9
TOB 14:12 = TOB 14:9
TOB 14:12-13 = TOB 14:8
TOB 14:12 ~ TOB 14:10
SIR 33:27 = SIR 33:27
SIR 33:28 = SIR 33:27-28
SIR 33:29 = SIR 33:28
TOB 10:11 = TOB 10:11
TOB 10:13 = TOB 10:12
TOB 10:12 = TOB 10:12
TOB 10:11 = TOB 10:13
''';

// «Душа горячая, как пылающий огонь»: в греческом — начало стиха 17.
const _vulHotSoul = '''
SIR 23:21 = SIR 23:16
SIR 23:22-24 = SIR 23:17
''';

// «Да славят святое имя Его»: стиха 17:9 у греческих изданий нет.
const _holyName = '''
SIR 17:8 = SIR 17:10
SIR 17:8 = SIR 17:9
''';

const _holyNameSynodal = '''
SIR 17:10 = SIR 17:8
SIR 17:9 = SIR 17:8
''';

// Последние слова Прем 2 и 9 в греческом — тоже отдельные стихи.
const _vulLastWords = '''
WIS 2:24-25 = WIS 2:24-25
WIS 9:18-19 = WIS 9:18-19
''';

// «Благословляю Тебя, Господи» — в греческом начало стиха 14.
const _vulTobias = '''
TOB 11:13 = TOB 11:11
TOB 11:14-15 = TOB 11:12
TOB 11:14 = TOB 11:11
TOB 11:16 = TOB 11:14
TOB 11:17 = TOB 11:14-15
''';

// «Не попробую здесь ничего», Тов 7: у Винокурова — начало стиха 12, а у KJV,
// через которую идёт общий счёт, — конец стиха 11.
const _vulMeal = '''
TOB 7:10 = TOB 7:12
TOB 7:14 = TOB 7:12
''';

const _mealDouay = '''
TOB 7:12 = TOB 7:10
TOB 7:12 = TOB 7:14
''';

// «Стыдитесь», Сир 41: Брентон, хорватский и другие переводы делят перечень
// мельче, чем Клементина и Синодальный.
const _shameLatin = '''
SIR 41:19 = SIR 41:23
SIR 41:20 = SIR 41:24
SIR 41:19 = SIR 41:24
SIR 41:21 = SIR 41:24-25
SIR 41:22 = SIR 41:25-26
SIR 41:23 = SIR 41:26-27
SIR 41:24 = SIR 41:27
SIR 41:25 = SIR 41:28
''';

const _shameSynodal = '''
SIR 41:19 = SIR 41:23
SIR 41:20 = SIR 41:24
SIR 41:21 = SIR 41:24-25
SIR 41:22 = SIR 41:25
SIR 41:23 = SIR 41:26
SIR 41:24 = SIR 41:26-27
SIR 41:25 = SIR 41:28
SIR 41:26-27 = SIR 41:29
''';

// LXX2012 рядом с Вульгатой: надписание Пс 10 у неё — отдельный стих, а Осия 6
// у обеих начинается раньше, чем в еврейском, но делится по-разному.
const _lxx2012Latin = '''
PSA 10:1 = PSA 10:2
PSA 10:2 = PSA 10:2
PSA 10:1 ~ PSA 10:1
HOS 6:1 = HOS 6:1-2
HOS 6:2 = HOS 6:2
HOS 6:3-4 = HOS 6:3
''';

// Завесы двора и смарагды, Исх 35: у Брентона и Винокурова они в стихе 12
// вместе с ковчегом.
const _court = 'EXO 35:11-14 = EXO 35:12\n';

// «Товия оставил дом Рагуила»: у перевода на ши это 10:13, а глава 11
// начинается под Ниневией.
const _departure = 'TOB 10:14 = TOB 10:14\n';

// «Жене и другу не давай власти… и имения» у перевода на хули — два стиха,
// и второй носит тот же номер.
const _power = '''
SIR 33:20 = SIR 33:19-20
''';

// Послание Иеремии у Синодального — своя книга, а делит стихи, как Вульгата;
// только «итак, не бойтесь их» у него — конец стиха 14, а не начало 15.
const _letterVulgate = '''
BAR 6:14 = BAR 6:14
BAR 6:15 = BAR 6:15
BAR 6:15 = BAR 6:14
BAR 6:16 = BAR 6:16
BAR 6:43 = BAR 6:43
BAR 6:14 = LJE 1:14
BAR 6:15 = LJE 1:15
BAR 6:15 = LJE 1:14
BAR 6:16 = LJE 1:16
BAR 6:43 = LJE 1:43
''';

// Послание Иеремии, Варух 6: «глаза полны пыли» и «досталась прохожему»
// у греческого — стихи с теми же номерами.
const _letter = '''
BAR 6:14 = BAR 6:13-14
BAR 6:15 = BAR 6:15
BAR 6:15 = BAR 6:14
BAR 6:16 = BAR 6:16
BAR 6:16 = BAR 6:15
BAR 6:43 = BAR 6:43
BAR 6:14 = LJE 1:13-14
BAR 6:15 = LJE 1:15
BAR 6:15 = LJE 1:14
BAR 6:16 = LJE 1:16
BAR 6:16 = LJE 1:15
BAR 6:43 = LJE 1:43
''';

// То же у Синодального: Послание у него — своя книга.
const _letterSynodal = '''
LJE 1:14 = BAR 6:13-14
LJE 1:15 = BAR 6:15
LJE 1:16 = BAR 6:16
LJE 1:16 = BAR 6:15
LJE 1:43 = BAR 6:43
LJE 1:14 = LJE 1:13-14
LJE 1:15 = LJE 1:15
LJE 1:16 = LJE 1:16
LJE 1:16 = LJE 1:15
LJE 1:43 = LJE 1:43
''';

// «И она вытерла слёзы»: у Crampon — первый стих главы 6.
const _tears = 'TOB 6:1 = TOB 5:23\n';

const _greekLxx = 'TOB 11:1-2 = TOB 11:1\n';

const _greekSynodal = '''
SIR 35:11 = SIR 35:11
SIR 35:12 = SIR 35:12
SIR 35:12 = SIR 35:11
''';

// «И перестала она плакать».
const _weeping = '''
TOB 5:21 = TOB 5:22
TOB 5:22 = TOB 5:23
TOB 5:22 = TOB 5:22
''';

// «Ленивого низлагает страх»: в еврейском тексте этого стиха нет, и у прочих
// схем под его номером — слова наушника.
const _slothful = 'PRO 18:8 = PRO 18:8\n';

// «Как хорошо обличённому показать раскаяние»: в греческом этого стиха нет,
// и общий счёт сводил его с «гораздо лучше обличить».
const _repentance = '''
SIR 20:2 = SIR 20:1
SIR 20:3 = SIR 20:2-3
''';

// «Что это? для чего это?», Сир 39: у KJV и WEB вопрос открывает стих 17.
const _question = '''
SIR 39:16 = SIR 39:21
SIR 39:17 = SIR 39:22-23
''';

// Исцеление Товита, Тов 11: «снялись бельма» — у Синодального стих 12,
// «Ты наказал и помиловал меня» — стих 14.
const _healing = '''
TOB 11:12-15 = TOB 11:11-14
''';

// Царь поставил яства, Даниил велел принести пепел: в греческом Виле
// каталога, у перевода на ши и у хорватского это два стиха, у KJV — один.
const _ashes = '''
DAN 14:12-13 = BEL 1:13-14
''';

const _ashesCroatian = '''
DAN 14:13-14 = BEL 1:13-14
''';

// Навин 24, у Винокурова: ковчег — ещё в стихе 33, а в 34 «сыны Израилевы
// пошли каждый в своё место». У Брентона всё это — конец стиха 33.
const _ark = '''
JOS 24:33-34 = JOS 24:33
JOS 24:35-36 = JOS 24:34
''';

// «Не умер ли и этот?»
const _grave = 'TOB 8:9-10 = TOB 8:9-10\n';

// «Похорони меня прилично» — и у KJV начало стиха 14:10, а не конец 14:9.
const _burial = 'TOB 14:9-10 = TOB 14:9-10\n';

// «После того отправился Товия»: у Crampon это 10:14, а в 11:1 путники уже
// под Ниневией.
const _farewell = '''
TOB 10:14 = TOB 10:13
TOB 11:1 = TOB 10:13
''';

// «И перестала она плакать»: у хорватского — отдельный стих 5:23.
const _tearsDried = 'TOB 5:22 = TOB 5:22\nTOB 5:23 = TOB 6:1\n';

// «Поручительство привело в разорение… изгнало из домов», Сир 29: у Crampon
// и хорватского — два стиха, как у него.
const _surety = '''
SIR 29:20-21 = SIR 29:17-18
''';

// Те же стихи рядом с KJV: у него «грешник» и «неблагодарный» — два стиха,
// а разорённые и изгнанные — один.
const _suretyApart = '''
SIR 29:16 = SIR 29:16-17
SIR 29:17-18 = SIR 29:18
''';

// Поручение и прощание, Тов 9 и 10: у Crampon и Вульгаты они поделены иначе.
const _crampon = '''
TOB 9:1 = TOB 9:1
TOB 9:2 = TOB 9:3
TOB 9:2 = TOB 9:1
TOB 9:3 = TOB 9:3
TOB 9:5 = TOB 9:5-6
TOB 9:6 = TOB 9:7-8
TOB 10:11 = TOB 10:11
TOB 10:12 = TOB 10:13
TOB 10:12 = TOB 10:12
TOB 10:13 = TOB 10:11
''';

// Ниже — стихи, чей текст начинается раньше стиха с тем же номером: другая
// сторона делит его на несколько, и открыть надо первый из них.

// «Озия взял его в дом свой», Иудифь 6: у Вульгаты ужин и ночная молитва —
// ещё два стиха.
const _supper = 'JDT 6:19-21 = JDT 6:21\n';

const _vulStarts = '''
NUM 15:17-18 = NUM 15:18
NUM 27:7-8 = NUM 27:8
SNG 6:12 = SNG 7:1
SNG 7:1 = SNG 7:1-2
TOB 6:6 = TOB 6:5-6
JDT 12:6-7 = JDT 12:7
JDT 12:13-14 = JDT 12:14
SIR 7:33-35 = SIR 7:31
SIR 12:15-16 = SIR 12:16
SIR 16:2-4 = SIR 16:3
SIR 16:16-17 = SIR 16:17
SIR 18:12-13 = SIR 18:13
SIR 22:10-12 = SIR 22:11
SIR 33:31 = SIR 33:31-32
SIR 33:32-33 = SIR 33:33
SIR 44:27 = SIR 45:1
SIR 45:1 = SIR 45:1
''';

const _vulPsalm = 'PSA 12:2-3 = PSA 12:3\n';

// То же у Чисел и Песни рядом с Синодальным.
const _vulLaw = '''
NUM 15:17-18 = NUM 15:18
NUM 27:7-8 = NUM 27:8
SNG 6:12 = SNG 7:1
SNG 7:1 = SNG 7:1-2
''';

// Раб, Сир 33, у перевода на хули.
const _vulHuli = '''
SIR 33:31 = SIR 33:30-31
SIR 33:32-33 = SIR 33:32
''';

// Вульгата рядом с KJV. Раб, Сир 33: «как душа твоя» и «как брат» у неё —
// один стих, а «если обидишь» и «уйдёт» — два. Прощание с Ионафаном, 1 Цар 20:
// «и встал Давид» — 20:43.
const _vulEnglish = '''
1SA 20:42-43 = 1SA 20:42
SIR 7:33-35 = SIR 7:31
SIR 16:16-17 = SIR 16:17
SIR 33:31 = SIR 33:30-31
SIR 33:32-33 = SIR 33:31
SIR 41:19-20 = SIR 41:16
''';

// Сир 33 у Брентона — конец главы 30.
const _vulBrenton = '''
SIR 33:31 = SIR 30:39-40
SIR 33:32-33 = SIR 30:40
''';

const _vulCrampon = '''
SIR 16:2-4 = SIR 16:3
SIR 16:16-17 = SIR 16:15
SIR 18:2-3 = SIR 18:3
SIR 18:10-11 = SIR 18:11
SIR 20:2-4 = SIR 20:3
''';

const _synodalCrampon = '''
SIR 16:2-4 = SIR 16:3
SIR 18:2-3 = SIR 18:3
SIR 18:10-11 = SIR 18:11
SIR 41:29 = SIR 42:1
SIR 42:1 = SIR 42:1
''';

const _synodalStarts = '''
SIR 1:9 = SIR 1:8-9
SIR 11:21 = SIR 11:20-21
SIR 12:17 = SIR 12:16-17
SIR 16:3 = SIR 16:2-4
SIR 16:17 = SIR 16:16-17
SIR 18:13 = SIR 18:12-13
SIR 22:13 = SIR 22:12-14
SIR 23:9 = SIR 23:8-9
SIR 33:20 = SIR 33:19-20
SIR 44:17 = SIR 44:16-17
SIR 45:1 = SIR 44:27
SIR 45:1 = SIR 45:1
''';

// Нидерландская Библия 1939 года, Сир 16.
const _dutchSynodal = '''
SIR 16:3 = SIR 16:2-4
SIR 16:17 = SIR 16:16-17
''';

// И Сир 22 у неё, Брентона и хорватского; раб, Сир 33, — у Crampon; хвала
// Иерусалима, Тов 13, — у хорватского.
const _dutchLatin = '''
SIR 16:3 = SIR 16:2-4
SIR 16:17 = SIR 16:16-17
SIR 22:11 = SIR 22:10-12
SIR 33:29-30 = SIR 33:31
SIR 33:31 = SIR 33:32-33
SIR 41:16 = SIR 41:19-20
TOB 13:11-12 = TOB 13:12
''';

const _fool = 'SIR 22:13 = SIR 22:12-14\n';

// «Я последний бодрственно потрудился», Сир 33: у Crampon и хули — один стих.
const _watch = 'SIR 33:16 = SIR 33:15-16\n';

// Рыбу испекли и съели ещё в стихе 5.
const _roast = 'TOB 6:6 = TOB 6:5-6\n';

// «Священные одежды Аарону» и «одежды сынам», Исх 35: у LXX2012 и греческой
// каталога — два стиха.
const _garments = '''
EXO 35:14 = EXO 35:15
EXO 35:18-19 = EXO 35:19
EXO 35:19 = EXO 35:15
''';

const _oil = '''
EXO 35:15 = EXO 35:14
EXO 35:19 = EXO 35:18-19
EXO 35:15 = EXO 35:19
''';

// Помазание Аарона, Лев 8: у Септуагинты — два стиха.
const _consecration = 'LEV 8:30 = LEV 8:29-30\n';

const _oilGreek = 'LEV 8:29-30 = LEV 8:30\n';

// «И сынам Израилевым объяви», Чис 27, — свой стих.
const _daughters = 'NUM 27:7-8 = NUM 27:8\n';

// LXX2012: одежды и «заповедай Аарону», Лев 6.
const _lxx2012Law = '''
EXO 35:14 = EXO 35:15
EXO 35:18-19 = EXO 35:19
EXO 35:19 = EXO 35:15
LEV 6:8-9 = LEV 6:9
''';

const _lxx2012Moses = '''
EXO 35:15 = EXO 35:14
EXO 35:19 = EXO 35:18-19
EXO 35:15 = EXO 35:19
LEV 6:9 = LEV 6:8-9
''';

// «Стыдись повторять слышанное»: у LXX2012 и Crampon это начало главы 42.
const _shameAlone = '''
SIR 42:1 = SIR 41:26-27
SIR 42:1 = SIR 42:1
''';

const _shameSecrets = 'SIR 42:1 = SIR 41:26-27\n';

const _shameEnglish = '''
SIR 42:1 = SIR 41:23-24
SIR 42:1 = SIR 42:1
''';

// «И оба спали в ту ночь», Тов 8: у перевода на ши — свой стих.
const _graveShi = '''
TOB 8:9-10 = TOB 8:9
TOB 8:10 = TOB 8:10
''';

// «И встал Давид», 1 Цар 20:42 у KJV: в еврейском и греческом тексте это
// уже 21:1, а у Синодального и Douay-Rheims — 20:43.
const _jonathan = '''
1SA 20:42 = 1SA 20:42
1SA 20:42 = 1SA 21:1
''';

// Глава 21 греческой каталога считает по-своему, а двадцатая — как все.
const _farewellGreek = '''
1SA 20:42 ~ 1SA 20:42
1SA 21:1 = 1SA 20:42
''';

// Септуагинта 2012 года продолжает английский счёт своими стихами: «сними
// обувь твою» у неё — Нав 5:16, а «мужа милости» — Сир 44:24.
const _captain = '''
JOS 5:15 = JOS 5:15
JOS 5:16 = JOS 5:15
''';

const _merciful = '''
SIR 45:1 = SIR 44:27
SIR 45:1 = SIR 45:1
SIR 44:24 = SIR 44:27
''';

const _mercifulLatin = '''
SIR 44:27 = SIR 45:1
SIR 45:1 = SIR 45:1
SIR 44:27 = SIR 44:24
''';

// То же у нидерландских: «мужа милости» и «Моисея» они делят на два стиха.
const _dutchMerciful = '''
SIR 44:26 = SIR 45:1
SIR 45:1 = SIR 45:1
SIR 44:26 = SIR 44:24
SIR 45:1 = SIR 44:24
''';

const _jonathanDouay = '1SA 20:42 = 1SA 20:42-43\n';

// Облачение первосвященника, Сир 50: маслина и «надевал одежду» у Вульгаты —
// один стих.
const _vestments = '''
SIR 50:11 = SIR 50:11-12
SIR 50:12 = SIR 50:12
''';

// «Не приблизились к Ниневии» и «ты знаешь, брат», Тов 11: в греческом тексте
// каталога — один стих.
const _nineveh = 'TOB 11:1-2 = TOB 11:1\n';

// «Уйди из Ниневии», Тов 14: у Crampon и перевода на ши — стих 9, а 8 —
// «служите Богу в истине»; «похорони меня» у всех — 10.
const _leave = '''
TOB 14:8 = TOB 14:9
TOB 14:9 = TOB 14:8
TOB 14:10 = TOB 14:10
''';

// То же рядом с изданиями, где «похорони меня» — ещё стих 9.
const _leaveSoon = '''
TOB 14:8 = TOB 14:9
TOB 14:9 = TOB 14:8
TOB 14:10 = TOB 14:9-10
''';

// Наставление Сарре и слова Едны, Тов 10: у Брентона — один стих.
const _blessing = 'TOB 10:13 = TOB 10:12-13\n';

// Уиклиф, Сир 17: «да славят имя Его» — конец стиха 8.
const _holyNameWycliffe = '''
SIR 17:8 = SIR 17:7-8
SIR 17:9 = SIR 17:8
''';

const _holyNameCrampon = '''
SIR 17:7 = SIR 17:8
SIR 17:8 = SIR 17:8-9
''';

// И Сир 20 у него рядом с Вульгатой: евнух и неправедный суд — один стих.
const _vulWycliffe = '''
SIR 17:7 = SIR 17:8
SIR 17:8 = SIR 17:8-9
SIR 20:1 = SIR 20:2
SIR 20:2-3 = SIR 20:3
SIR 20:4 = SIR 20:4
''';

// «Стыдитесь», Сир 41, рядом с KJV: «отказ в даре» — ещё его стих 19.
const _shameKing = '''
SIR 41:18-19 = SIR 41:18
SIR 41:19-21 = SIR 41:19
SIR 41:21-22 = SIR 41:20
SIR 41:22-23 = SIR 41:21
''';

// «Но не всегда будет мрак там, где теперь он сгустел», Ис 8–9: у Винокурова
// это место — свой стих 8:23, у KJV — начало 9:1, в еврейском счёте — 8:23.
// Там, где эти слова — конец 8:22 (Синодальный, Септуагинта, Вульгата), стих
// ведёт общий счёт. Остальной текст 9:1 у Винокурова — под тем же номером,
// и место 9:1 остаётся там.
const _gloom = '''
ISA 9:1 = ISA 9:1
ISA 8:23 = ISA 9:1
''';

const _gloomHebrew = '''
ISA 9:1 = ISA 8:23
ISA 8:23 = ISA 8:23
''';

// «Снялись бельма» и «увидел сына», Тов 11: у Синодального — один стих, 12,
// у Crampon и перевода на ши — 12 и 13.
const _sightSynodal = '''
TOB 11:10-11 = TOB 11:11
TOB 11:12 = TOB 11:12-13
TOB 11:13-14 = TOB 11:14-15
''';

const _sightCrampon = '''
TOB 11:11 = TOB 11:10-11
TOB 11:12-13 = TOB 11:12
TOB 11:14-15 = TOB 11:13-14
''';

// Товит 5 у Crampon: приветствие, «проводишь ли сына моего» и ответ — один
// стих 10, а у Вульгаты — пять.
const _guideHired = '''
TOB 5:10 = TOB 5:11-15
TOB 5:15 = TOB 5:14
''';

// Бельма у Вульгаты: «стал сходить бельмо» и «Товия снял его» — два стиха.
const _sightLatin = '''
TOB 11:11 = TOB 11:13
TOB 11:12 = TOB 11:14-15
TOB 11:11 = TOB 11:14
''';

// «Царь вошёл с Даниилом в храм Вила», Дан 14: у хорватского — свой стих 10,
// у Синодального — начало стиха 11.
const _belSynodal = '''
DAN 14:8 = DAN 14:8-9
DAN 14:9 = DAN 14:10
DAN 14:9 = DAN 14:9
DAN 14:10-11 = DAN 14:11
DAN 14:11-12 = DAN 14:12-13
DAN 14:13-14 = DAN 14:14
''';

// Ниже — главы схем `engalt` и `engalt2`: издания, которые делят их по-своему
// (таблицы `tool/greek_order/*.engalt.tsv` и `*.engalt2.tsv`).

const _ownVulgate = '''
TOB 11:12 = TOB 11:13-15
TOB 11:14-15 = TOB 11:17
TOB 11:15 = TOB 11:19
TOB 12:2 = TOB 12:2
TOB 12:2 = TOB 12:4
TOB 13:11 = TOB 13:13-15
TOB 14:8 = TOB 14:10
TOB 14:9 = TOB 14:11
TOB 14:10 = TOB 14:12-13
SIR 12:5 = SIR 12:6
SIR 12:7 = SIR 12:7
SIR 12:6 = SIR 12:7
SIR 12:16-17 = SIR 12:15-16
SIR 12:18 = SIR 12:17-19
SIR 17:9-10 = SIR 17:8
SIR 23:5 = SIR 23:5
SIR 23:16 = SIR 23:21
SIR 23:17 = SIR 23:22-24
SIR 32:1 = SIR 32:1-2
SIR 32:2 = SIR 32:3
SIR 33:27 = SIR 33:27-28
SIR 33:28 = SIR 33:28-29
SIR 33:31-32 = SIR 33:31
SIR 33:32 = SIR 33:32
SIR 33:33 = SIR 33:33
SIR 41:16 = SIR 41:19-20
SIR 41:19 = SIR 41:23
SIR 41:20-21 = SIR 41:24
SIR 41:21-22 = SIR 41:25
SIR 41:22 = SIR 41:26
SIR 41:23-24 = SIR 41:27
SIR 41:25 = SIR 41:28
SIR 47:23 = SIR 47:26-28
SIR 47:24-25 = SIR 47:29
SIR 47:25 = SIR 47:30-31
BAR 6:15 = BAR 6:14
BAR 6:16 = BAR 6:15
BAR 6:15 = BAR 6:15
BAR 6:17 = BAR 6:15-16
BAR 6:40-41 = BAR 6:39-40
BAR 6:42 = BAR 6:41
BAR 6:41 = BAR 6:41
BAR 6:43-48 = BAR 6:42-47
BAR 6:48 = BAR 6:46
BAR 6:49-52 = BAR 6:48-51
''';

const _ownSynodal = '''
TOB 11:1 = TOB 10:13
TOB 11:11-12 = TOB 11:10
TOB 11:12 = TOB 11:11-12
TOB 11:13 = TOB 11:12
TOB 11:14 = TOB 11:13
TOB 11:14 = TOB 11:12
TOB 11:15 = TOB 11:14
TOB 14:9 = TOB 14:9
TOB 14:10 = TOB 14:8
TOB 14:10 = TOB 14:10
SIR 23:9 = SIR 23:8-9
SIR 23:16 = SIR 23:20
SIR 23:17 = SIR 23:21-23
SIR 17:9-10 = SIR 17:8
SIR 33:20 = SIR 33:19-20
SIR 33:31-32 = SIR 33:31-32
SIR 33:32-33 = SIR 33:33
SIR 41:19 = SIR 41:23
SIR 41:20-21 = SIR 41:24
SIR 41:21-22 = SIR 41:25
SIR 41:22-24 = SIR 41:26
SIR 41:24 = SIR 41:27
SIR 41:25 = SIR 41:28
SIR 41:26-27 = SIR 41:29
SIR 47:23 = SIR 47:26-28
SIR 47:24 = SIR 47:29
SIR 47:25 = SIR 47:30-31
BAR 6:41-52 = LJE 1:40-51
BEL 1:8 = DAN 14:8-9
BEL 1:9 = DAN 14:10
BEL 1:9 = DAN 14:9
BEL 1:10-11 = DAN 14:11
BEL 1:11-12 = DAN 14:12-13
BEL 1:13-14 = DAN 14:14
''';

const _ownSlave = '''
SIR 33:31-32 = SIR 33:31-32
SIR 33:32-33 = SIR 33:33
''';

const _ownHebrew = '''
SIR 33:31-32 = SIR 33:31-32
SIR 33:32-33 = SIR 33:33
SIR 47:24-25 = SIR 47:24
SIR 47:25 = SIR 47:25
''';

// «Да славят имя Его» и «чтобы возвещали дела Его», Сир 17: два стиха
// греческого текста каталога у прочих — один.
const _ownNameApart = 'SIR 17:9-10 = SIR 17:10\n';

const _ownNameAlone = 'SIR 17:9-10 = SIR 17:8\n';

const _ownHuli = '''
SIR 17:8-9 = SIR 17:8
SIR 17:10 = SIR 17:9
SIR 33:20 = SIR 33:19-20
SIR 33:31-32 = SIR 33:30-31
SIR 33:32-33 = SIR 33:32
''';

const _ownCrampon = '''
SIR 41:26-27 = SIR 42:1
BEL 1:8 = DAN 14:7
BEL 1:9 = DAN 14:8
BEL 1:9 = DAN 14:7
BEL 1:10-11 = DAN 14:9
BEL 1:11-14 = DAN 14:10-13
''';

// Хули и ток-писин, Тов 11: желчь и бельма — один стих, «пал ему на шею»
// и «вижу тебя» — тоже.
const _ownSight = '''
TOB 11:11-12 = TOB 11:11
TOB 11:12 = TOB 11:12
TOB 11:14 = TOB 11:13-14
''';

// «Товия отправился, благословляя Бога» — у прочих ещё стих 10:14.
const _ownFarewell = '''
TOB 11:1 = TOB 10:14
TOB 11:1 = TOB 11:1
''';

const _ownLetter = '''
BAR 6:43-44 = BAR 6:42-43
''';

const _ownDouay = '''
TOB 14:8-9 = TOB 14:8
TOB 14:10 = TOB 14:9-10
SIR 33:31-32 = SIR 33:29-30
SIR 33:32-33 = SIR 33:31
''';

const _ownWycliffe = '''
SIR 33:31-32 = SIR 33:30
SIR 33:32-33 = SIR 33:31
''';

const _ownCroatian = '''
TOB 11:11-12 = TOB 11:11
TOB 11:12 = TOB 11:12
TOB 11:14 = TOB 11:13-14
TOB 11:15 = TOB 11:14-15
''';

const _wycliffeVulgate = '''
SIR 33:30 = SIR 33:31
SIR 33:31 = SIR 33:32-33
''';

const _wycliffeSlave = '''
SIR 33:30 = SIR 33:31-32
SIR 33:31 = SIR 33:33
''';

const _wycliffeWatch = 'SIR 33:16 = SIR 33:15-16\n';

const _wycliffeHuli = '''
SIR 33:30 = SIR 33:30-31
SIR 33:31 = SIR 33:32
''';

const _wycliffeCrampon = '''
SIR 33:30 = SIR 33:29-30
SIR 33:31 = SIR 33:31
''';

const _croatianSynodal = '''
TOB 10:14 = TOB 10:13
TOB 11:1 = TOB 10:13
TOB 11:11-12 = TOB 11:10-11
TOB 11:12-13 = TOB 11:12
TOB 11:14 = TOB 11:13
TOB 11:13 = TOB 11:13
TOB 11:14-15 = TOB 11:14
''';

// Ниже — счёт `dutch` (OpenVertaling и OpenWoord): перевод с греческого,
// но короткими стихами Вульгаты, которая сам рассказ ведёт иначе.

const _dutchVulTobit = '''
TOB 1:4-5 = TOB 1:4-5
TOB 1:6-7 = TOB 1:6
TOB 1:8 = TOB 1:7
TOB 1:16 = TOB 1:16-17
TOB 1:15 = TOB 1:16
TOB 1:17-18 = TOB 1:18
TOB 2:14 = TOB 2:21
TOB 2:15 = TOB 2:22-23
TOB 5:5-6 = TOB 5:5-6
TOB 5:7-8 = TOB 5:7
TOB 5:9 = TOB 5:8
TOB 5:9 ~ TOB 5:15
TOB 5:10-11 = TOB 5:9-10
TOB 5:21 = TOB 5:14
TOB 5:16-21 = TOB 5:19
TOB 5:24 = TOB 5:21
TOB 5:22-23 = TOB 5:21
TOB 5:22 ~ TOB 5:20
TOB 5:24 = TOB 5:22
TOB 5:25 = TOB 5:23
TOB 5:25 = TOB 5:22
TOB 6:17-18 = TOB 6:16
TOB 6:19-20 = TOB 6:19
TOB 6:22 = TOB 6:22
TOB 6:21 = TOB 6:22
TOB 6:23 = TOB 6:22
TOB 7:1-2 = TOB 7:1-2
TOB 7:2 = TOB 7:1
TOB 6:23 = TOB 7:1
TOB 10:7-8 = TOB 10:7
TOB 10:9 ~ TOB 10:7
TOB 10:11 = TOB 10:8-9
TOB 10:10 = TOB 10:9
TOB 10:11 = TOB 10:10
TOB 10:12-13 = TOB 10:11
TOB 10:12 = TOB 10:12-13
TOB 11:1 = TOB 11:1
TOB 10:13 = TOB 11:1
TOB 11:10 = TOB 11:10
TOB 11:10 = TOB 11:13-15
TOB 11:11 = TOB 11:11
TOB 11:12-15 = TOB 11:17
TOB 11:12 = TOB 11:16
TOB 13:4 = TOB 13:5-6
TOB 13:5-8 = TOB 13:6-9
TOB 13:18-19 = TOB 13:21
TOB 13:18 ~ TOB 13:20
TOB 14:9 = TOB 14:12
TOB 14:9 = TOB 14:10-11
TOB 14:9 = TOB 14:13
TOB 14:10-11 ~ TOB 14:12
TOB 14:12 ~ TOB 14:11
TOB 14:13 ~ TOB 14:13
''';

// Страх Рагуила за Товию, Тов 7: у Вульгаты он — стих 11, а отказ от еды — 10.
const _dutchFear = '''
TOB 7:9-10 = TOB 7:9
TOB 7:11 = TOB 7:11
TOB 7:12 = TOB 7:10
TOB 7:12-13 = TOB 7:14
''';

const _dutchVulJudith = '''
JDT 3:10 = JDT 3:12
JDT 3:11-12 = JDT 3:13
JDT 6:17 = JDT 6:19-20
JDT 6:18 = JDT 6:21
JDT 7:7 = JDT 7:6
JDT 7:6 = JDT 7:6
JDT 7:7 = JDT 7:7
JDT 9:10-11 = JDT 9:12
JDT 9:12 = JDT 9:14
JDT 9:16-17 = JDT 9:17
JDT 11:10 = JDT 11:10-11
JDT 11:11-12 = JDT 11:12
JDT 11:14 = JDT 11:14
JDT 11:15 = JDT 11:15
JDT 11:14 = JDT 11:15
JDT 11:16 = JDT 11:15
JDT 11:17 = JDT 11:16-17
JDT 13:4-6 = JDT 13:5-7
JDT 13:7 = JDT 13:8-9
JDT 13:8 = JDT 13:9
JDT 13:9-10 = JDT 13:10
JDT 13:11 = JDT 13:11
''';

const _dutchVulMaccabees = '''
1MA 1:21 = 1MA 1:21
1MA 1:22 = 1MA 1:22
1MA 1:22 = 1MA 1:21
1MA 1:23 = 1MA 1:23
1MA 1:52-55 = 1MA 1:51-54
''';

const _dutchVulSirach = '''
SIR 1:12 = SIR 1:13
SIR 1:12 = SIR 1:19
SIR 1:17 = SIR 1:23
SIR 1:18 = SIR 1:22
SIR 3:14-15 = SIR 3:15
SIR 3:16 = SIR 3:16
SIR 3:17 = SIR 3:17
SIR 3:16 = SIR 3:17
SIR 7:31-32 = SIR 7:34
SIR 7:33 = SIR 7:35
SIR 9:10-11 = SIR 9:12-13
SIR 13:9-10 = SIR 13:10
SIR 13:9 ~ SIR 13:9
SIR 13:10 = SIR 13:11
SIR 24:1-2 = SIR 24:1-2
SIR 24:1-2 ~ SIR 24:3-4
SIR 24:10-11 = SIR 24:14-15
SIR 28:15-16 = SIR 28:16-17
SIR 28:16 ~ SIR 28:18
SIR 31:21 = SIR 31:22
SIR 31:21 = SIR 31:24
SIR 31:22 = SIR 31:23
SIR 31:30 = SIR 31:32
SIR 31:31 = SIR 31:33
SIR 31:31 = SIR 31:35
SIR 31:31 ~ SIR 31:34
SIR 33:30 = SIR 33:31
SIR 33:31 = SIR 33:32-33
SIR 34:16 = SIR 34:17-18
SIR 34:17 = SIR 34:19
SIR 34:18 = SIR 34:20
SIR 34:17 = SIR 34:20
SIR 36:18 = SIR 36:18
SIR 36:19 = SIR 36:18-19
SIR 38:28-30 = SIR 38:28
SIR 38:31-33 = SIR 38:29-31
SIR 38:38 = SIR 38:36-37
SIR 38:39 = SIR 38:38
SIR 39:18 = SIR 39:19
SIR 39:18 = SIR 39:18
SIR 39:19 = SIR 39:20
SIR 39:19 = SIR 39:19
SIR 39:20 = SIR 39:21
SIR 39:21 = SIR 39:22
SIR 39:25 = SIR 39:26
SIR 39:20 = SIR 39:26
SIR 41:22-24 = SIR 41:22-24
SIR 41:23 = SIR 41:24
SIR 41:25 = SIR 41:25-26
SIR 41:26 = SIR 41:26-27
SIR 41:27-28 = SIR 41:27-28
SIR 44:12 = SIR 44:12
SIR 44:12 = SIR 44:11
SIR 44:13 = SIR 44:13
SIR 44:13 = SIR 44:12
SIR 44:14 = SIR 44:13
SIR 47:22 = SIR 47:22-23
SIR 47:23-24 = SIR 47:24
SIR 47:25 = SIR 47:25
SIR 47:26 = SIR 47:26-28
SIR 47:27 = SIR 47:29
SIR 47:28 = SIR 47:30-31
SIR 50:4-5 = SIR 50:4-5
SIR 50:6-7 = SIR 50:6-7
SIR 50:7 = SIR 50:8
SIR 50:6 = SIR 50:8
SIR 50:10-12 = SIR 50:11-13
SIR 50:13 = SIR 50:13-15
SIR 50:14 = SIR 50:15
SIR 51:7 = SIR 51:7
SIR 51:8 = SIR 51:8-9
''';

const _dutchRso = '''
1ES 3:17-18 = 1ES 3:17
1ES 3:19 = 1ES 3:18
2ES 9:14 = 2ES 9:14-15
2ES 9:15 = 2ES 9:15
2ES 9:16-17 = 2ES 9:16-17
TOB 5:5-6 = TOB 5:4
TOB 5:7-8 = TOB 5:5
TOB 11:10 = TOB 11:9-11
TOB 11:11 = TOB 11:12
TOB 11:10 = TOB 11:12
TOB 11:12 = TOB 11:13
TOB 11:11 = TOB 11:13
TOB 11:13-14 = TOB 11:13
TOB 11:14-17 = TOB 11:14
SIR 3:21 = SIR 3:19
SIR 13:15-18 = SIR 13:16-19
SIR 17:6 = SIR 17:5-6
SIR 17:5 ~ SIR 17:5
SIR 17:7-8 = SIR 17:7-8
SIR 17:7 = SIR 17:8
SIR 20:7 = SIR 20:2-3
SIR 22:10 = SIR 22:9
SIR 22:11-12 = SIR 22:10
SIR 36:17-18 = SIR 36:16-17
SIR 36:19 = SIR 36:18-19
SIR 37:12 = SIR 37:11-13
SIR 37:13 = SIR 37:14-16
SIR 38:28-29 = SIR 38:27
SIR 38:30-33 = SIR 38:28-31
SIR 39:18 = SIR 39:17-18
SIR 39:19 = SIR 39:19-20
SIR 47:23-24 = SIR 47:24
SIR 47:25 = SIR 47:25
SIR 47:26 = SIR 47:26-28
SIR 47:27 = SIR 47:29
SIR 47:28 = SIR 47:30-31
SIR 47:27 = SIR 47:30
''';

// «Горячая душа — как пылающий огонь», Сир 23: у KJV — конец стиха 16,
// у греческого и у переводов с него — начало 17-го.
const _dutchHotSoul = '''
SIR 23:19 = SIR 23:16
SIR 23:20-22 = SIR 23:17
''';

// «Признающий вину избежит вреда», Сир 20: у греческого — свой стих 3.
const _dutchReproof = '''
SIR 20:1 = SIR 20:2-3
''';

// «Рассыпает снег, как птиц», Сир 43: у KJV — конец стиха 17.
const _dutchSnow = '''
SIR 43:17 = SIR 43:17
SIR 43:17-18 = SIR 43:16
SIR 43:18 = SIR 43:17
SIR 43:19-20 = SIR 43:18
''';

// Бегство демона и любовь Товии, Тов 6: у KJV всё это — стих 17.
const _dutchDemon = '''
TOB 6:20-22 = TOB 6:18
TOB 6:23 = TOB 6:19
TOB 7:1-2 = TOB 7:1-2
TOB 7:2 = TOB 7:1
TOB 6:23 = TOB 7:1
''';

// «И не знал, что это ангел», Тов 5: у KJV — начало стиха 5, у греческого —
// конец стиха 4.
const _dutchAngel = '''
TOB 5:5-6 = TOB 5:4
TOB 5:7-8 = TOB 5:5
''';

// А у ток-писина и хули эти слова начинают стих 5, как у KJV, но там нет
// и слов «это был ангел»: они тоже в стихе 5.
const _dutchAngelTokPisin = '''
TOB 5:5 = TOB 5:4
TOB 5:6-8 = TOB 5:5
''';

// Любовь Товии и приход в Екбатаны, Тов 6–7: глава 7 у Винокурова — по счёту
// Брентона, а любовь Товии — в главе 6.
const _dutchEcbatana = '''
TOB 6:23 = TOB 6:17
TOB 6:23 = TOB 7:1
TOB 7:1-2 = TOB 7:1-2
TOB 7:2 = TOB 7:1
''';

// Обращение к Богу, Тов 13: у хорватского стих 6 KJV — три стиха.
const _dutchTurn = '''
TOB 13:4 = TOB 13:5-6
TOB 13:5 = TOB 13:7
TOB 13:6-7 = TOB 13:8
''';

// «Там вход в Иудею», Иудифь 4: у перевода на ши — свой стих 7.
const _dutchPasses = '''
JDT 4:5-6 = JDT 4:6-7
''';

// Враги Даниила во рву, Дан 14: у Crampon — свой стих.
const _denKingSpeaks = '''
DAN 14:40 = DAN 14:40-41
DAN 14:41 = DAN 14:42
''';

// Просьба Товии отпустить его, Тов 10: у Брентона — свой стих 8.
const _dutchBrenton = '''
TOB 10:7-9 = TOB 10:7
TOB 10:10 = TOB 10:8
TOB 10:12 = TOB 10:12-13
TOB 10:13 = TOB 10:13
''';

// «Возьми слугу и двух верблюдов», Тов 9: у Crampon клятва Рагуила — уже
// после счёта дней.
const _dutchCamels = '''
TOB 9:2-3 = TOB 9:2
TOB 9:3 = TOB 9:3
TOB 9:4-5 = TOB 9:4
TOB 9:6-7 = TOB 9:5
TOB 9:3 = TOB 9:5
''';

// Та же просьба у Винокурова и хорватского: ответ тестя у них — стих 9.
const _dutchLeave = '''
TOB 10:7-9 = TOB 10:7
TOB 10:10 = TOB 10:8
TOB 10:11 = TOB 10:9-10
TOB 10:12 = TOB 10:11-12
TOB 10:13 = TOB 10:13-14
''';

// Прощание Едны и отъезд, Тов 10: у Crampon — стихи 13 и 14.
const _dutchFarewell = '''
TOB 10:12 = TOB 10:11-12
TOB 10:13 = TOB 10:13-14
''';

// «Отпусти меня», Тов 10: у Винокурова и хорватского просьба — стих 8,
// у Вульгаты — стих 9, уже после ответа тестя.
const _leaveLatin = '''
TOB 10:8 = TOB 10:9
TOB 10:9 = TOB 10:8-9
''';

// Вопль вдовы, Сир 35: у Вульгаты слёзы и вопль — один стих, а «они восходят
// до неба» — её вставка.
const _widow = '''
SIR 35:18-19 = SIR 35:18
SIR 35:19 ~ SIR 35:19
''';

// Драгоценные камни Иерусалима, Тов 13: у Вульгаты — стих 21, а «блажен
// я» — её вставка.
const _jewels = '''
TOB 13:21 = TOB 13:16
TOB 13:20 ~ TOB 13:16
''';

// «Перед истиной Божией и заветом», Сир 41: у KJV — конец стиха 19.
const _dutchCovenant = '''
SIR 41:23-24 = SIR 41:19-20
SIR 41:24-25 = SIR 41:21
SIR 41:25 = SIR 41:22
''';

// «Дети, храните наставление», Сир 41: у Библии 1939 года — начало стиха 16.
const _dutchHidden = '''
SIR 41:18 = SIR 41:14
SIR 41:20 = SIR 41:16
SIR 41:17 = SIR 41:16
''';

// «Благословен Ты, Боже», Тов 11: у Винокурова и хорватского — стих 14.
const _dutchBlessed = '''
TOB 11:11 = TOB 11:13
TOB 11:12-15 = TOB 11:14
TOB 11:16-17 = TOB 11:15
''';
