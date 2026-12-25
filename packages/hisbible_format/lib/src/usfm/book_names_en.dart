/// Английские названия книг: номер книги справочника → названия.
///
/// В списке: полное название и короткое справочника, сокращения SBL
/// (`Exod`, `1 Kgs`), обиходные (`Ex`, `Mt`, `Jn`), единственное число
/// у Kings (`1 King`) и Psalm, римские цифры у нумерованных книг
/// (`I Samuel`, `II Kings`). Имя с пробелом узнаётся и без него, имя
/// без пробела после цифры — и с ним (`2Sam` и `2 Sam`).
final Map<int, List<String>> englishBookNames = {
  for (final MapEntry(:key, :value) in _base.entries)
    key: [...value, ..._withRoman(value)],
};

// Римская цифра вместо арабской в начале: `1 Sam` → `I Sam`.
Iterable<String> _withRoman(List<String> names) sync* {
  const roman = {'1': 'I', '2': 'II', '3': 'III', '4': 'IV'};
  for (final name in names) {
    final match = RegExp(r'^([1-4]) (.+)$').firstMatch(name);
    if (match != null) {
      yield '${roman[match[1]]!} ${match[2]}';
    }
  }
}

const Map<int, List<String>> _base = {
  10: ['Genesis', 'Gen', 'Gn'],
  20: ['Exodus', 'Exo', 'Exod', 'Ex'],
  30: ['Leviticus', 'Lev', 'Lv'],
  40: ['Numbers', 'Num', 'Nm', 'Nu'],
  50: ['Deuteronomy', 'Deu', 'Deut', 'Dt'],
  60: ['Joshua', 'Josh', 'Jos'],
  70: ['Judges', 'Judg', 'Jdg', 'Jg'],
  71: ['Judg B', 'Judges (Vaticanus)'],
  80: ['Ruth', 'Rut'],
  90: ['1 Samuel', '1Sam', '1 Sam', '1 Sa', '1 Sm'],
  100: ['2 Samuel', '2Sam', '2 Sam', '2 Sa', '2 Sm'],
  110: ['1 Kings', '1 King', '1Kin', '1 Kin', '1 Kgs', '1 Ki'],
  120: ['2 Kings', '2 King', '2Kin', '2 Kin', '2 Kgs', '2 Ki'],
  130: ['1 Chronicles', '1Chr', '1 Chr', '1 Chron', '1 Ch'],
  140: ['2 Chronicles', '2Chr', '2 Chr', '2 Chron', '2 Ch'],
  145: [
    'Prayer of Manasseh',
    'PrMan',
    'Pr Man',
    'Prayer of Manasses',
    'Manasseh',
  ],
  150: ['Ezra', 'Ezr'],
  160: ['Nehemiah', 'Neh'],
  165: ['1 Esdras', '1 Esd', '1Esd'],
  170: ['Tobit', 'Tob'],
  171: ['Tob S', 'Tobit (Sinaiticus)'],
  180: ['Judith', 'Jdt', 'Jth'],
  190: ['Esther', 'Esth', 'Est'],
  192: [
    'Additions to Esther',
    'EsthGr',
    'Add Esth',
    'AddEsth',
    'Rest of Esther',
  ],
  220: ['Job'],
  230: ['Psalms', 'Psalm', 'Ps', 'Psa', 'Pss', 'Psm'],
  235: ['Psalms of Solomon', 'Psalm of Solomon', 'PsSol', 'Pss Sol'],
  240: ['Proverbs', 'Prov', 'Prv'],
  245: ['Odes'],
  250: ['Ecclesiastes', 'Eccl', 'Eccles', 'Ecc'],
  260: [
    'Song of Solomon',
    'Song',
    'Song of Songs',
    'Canticles',
    'Cant',
    'SoS',
    'Song of Sol',
  ],
  270: ['Wisdom of Solomon', 'Wis', 'Wisdom', 'Wsd'],
  280: ['Sirach', 'Sir', 'Ecclesiasticus', 'Ecclus', 'Wisdom of Sirach'],
  290: ['Isaiah', 'Isa', 'Is'],
  300: ['Jeremiah', 'Jer'],
  305: [
    'Prayer of Azariah',
    'PrAz',
    'Pr Az',
    'Prayer of Azariah and the Song of the Three',
  ],
  310: ['Lamentations', 'Lam'],
  315: ['Epistle of Jeremiah', 'EpJer', 'Ep Jer', 'Letter of Jeremiah'],
  320: ['Baruch', 'Bar'],
  323: [
    'Song of the Three Young Men',
    'SgThr',
    'Sg Thr',
    'Song of the Three',
    'Song of the Three Children',
  ],
  325: ['Susanna', 'Sus'],
  330: ['Ezekiel', 'Ezek', 'Eze', 'Ezk'],
  340: ['Daniel', 'Dan', 'Dn'],
  341: ['Dan LXX', 'Daniel (Septuagint)'],
  345: ['Bel and the Dragon', 'Bel'],
  350: ['Hosea', 'Hos'],
  360: ['Joel'],
  370: ['Amos', 'Am'],
  380: ['Obadiah', 'Oba', 'Obad'],
  390: ['Jonah', 'Jona', 'Jnh'],
  400: ['Micah', 'Mic'],
  410: ['Nahum', 'Nah'],
  420: ['Habakkuk', 'Hab'],
  430: ['Zephaniah', 'Zeph', 'Zep'],
  440: ['Haggai', 'Hag'],
  450: ['Zechariah', 'Zech', 'Zec'],
  460: ['Malachi', 'Mal'],
  462: ['1 Maccabees', '1Mac', '1 Mac', '1 Macc'],
  464: ['2 Maccabees', '2Mac', '2 Mac', '2 Macc'],
  466: ['3 Maccabees', '3Mac', '3 Mac', '3 Macc'],
  467: ['4 Maccabees', '4Mac', '4 Mac', '4 Macc'],
  468: ['2 Esdras', '2 Esd', '2Esd'],
  470: ['Matthew', 'Mat', 'Matt', 'Mt'],
  480: ['Mark', 'Mar', 'Mk'],
  490: ['Luke', 'Luk', 'Lk'],
  500: ['John', 'Joh', 'Jn'],
  510: ['Acts', 'Act', 'Ac'],
  520: ['Romans', 'Rom'],
  530: ['1 Corinthians', '1Cor', '1 Cor', '1 Co'],
  540: ['2 Corinthians', '2Cor', '2 Cor', '2 Co'],
  550: ['Galatians', 'Gal'],
  560: ['Ephesians', 'Eph'],
  570: ['Philippians', 'Phil', 'Php'],
  580: ['Colossians', 'Col'],
  590: ['1 Thessalonians', '1Ths', '1 Ths', '1 Thess', '1 Thes', '1 Th'],
  600: ['2 Thessalonians', '2Ths', '2 Ths', '2 Thess', '2 Thes', '2 Th'],
  610: ['1 Timothy', '1Tim', '1 Tim', '1 Ti'],
  620: ['2 Timothy', '2Tim', '2 Tim', '2 Ti'],
  630: ['Titus', 'Tit'],
  640: ['Philemon', 'Phlm', 'Phm', 'Philem'],
  650: ['Hebrews', 'Heb'],
  660: ['James', 'Jam', 'Jas', 'Jm'],
  670: ['1 Peter', '1Pet', '1 Pet', '1 Pe', '1 Pt'],
  680: ['2 Peter', '2Pet', '2 Pet', '2 Pe', '2 Pt'],
  690: ['1 John', '1Jn', '1 Jn', '1 Jhn'],
  700: ['2 John', '2Jn', '2 Jn', '2 Jhn'],
  710: ['3 John', '3Jn', '3 Jn', '3 Jhn'],
  720: ['Jude', 'Jud'],
  730: ['Revelation', 'Rev', 'Rv', 'Revelation of John'],
  780: ['To the Laodiceans', 'Lao', 'Laodiceans', 'Epistle to the Laodiceans'],
};
