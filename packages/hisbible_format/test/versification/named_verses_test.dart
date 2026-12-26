import 'package:hisbible_format/hisbible_format.dart';
import 'package:hisbible_format/src/versification/named_vrs.dart';
import 'package:test/test.dart';

/// Стихи, связанные поимённо (`named_vrs.dart`), в обе стороны, как их делят
/// тексты Клементины, Douay-Rheims и Синодального перевода.
///
/// `24>16` — стих 24 открывает 16 и делит текст только с ним, `25>16(16,17)` —
/// с 16 и 17, `20>16()` — открывает 16, а общего текста у них нет: вставка
/// Вульгаты.
const named = <(String, String), String>{
  ('vul', 'rso'): '''
TOB 1: 1>1(1,2) 2>2 3>3
TOB 3: 11>11 13>11 24>16 25>16(16,17)
TOB 5: 9>7 10>9
TOB 6: 19>17(17,18) 22>18
TOB 7: 10>11 11>11 14>11
TOB 8: 11>9 12>10
TOB 9: 1>1(1,2) 3>2
TOB 10: 11>11(11,12) 12>12 13>12
TOB 11: 8>7(6,7) 14>11(11,12) 15>12 16>13 17>13(13,14) 19>14
TOB 13: 20>16() 21>16 22>17(17,18) 23>18
TOB 14: 10>9 11>9 12>10(8,10) 13>8
JDT 4: 15>13
JDT 8: 9>9(9,10) 10>11
JDT 9: 6>7 9>7 10>7(7,8) 11>8
JDT 10: 17>23 20>23
JDT 11: 14>17 15>18(17,18,19) 16>19 17>19
JDT 12: 6>7 7>7 13>14 14>14
JDT 13: 10>8(8,9) 11>9(9,10) 12>10
WIS 4: 8>8(8,9) 9>9
WIS 5: 24>23(23,24)
WIS 6: 1>1() 2>1 24>22(22,23,24)
WIS 9: 18>18 19>19
WIS 10: 1>1 2>1(1,2)
WIS 19: 12>12 13>13
SIR 1: 2>2(2,3) 3>3 10>9(9,10) 13>13 14>14 15>14 19>13 26>25 31>25 32>25
SIR 2: 10>10() 11>10 12>10
SIR 7: 19>17(17,19) 33>33 34>33(33,34) 35>34
SIR 10: 23>22(22,23)
SIR 11: 12>12 13>13
SIR 13: 16>16 17>17 18>18
SIR 15: 3>3(3,4) 4>4(4,5) 5>5 15>15() 16>15
SIR 16: 20>20 21>21 22>22(21,22)
SIR 17: 1>1(1,3) 2>1(1,3) 11>11(11,12) 12>12 29>28(28,29)
SIR 19: 16>16(16,17) 17>17(17,18) 18>18
SIR 20: 1>1 4>2(2,3) 17>16 18>16(16,17) 19>17()
SIR 22: 10>9 11>10 12>10 21>19 22>20 23>20
SIR 23: 27>26 28>27(27,28)
SIR 24: 14>10(10,11) 15>11(11,12)
SIR 25: 13>13 14>14 15>14
SIR 26: 15>14(14,15) 21>20(20,21)
SIR 27: 26>25(25,26)
SIR 28: 6>6 7>6 8>7 9>8 10>9 11>10 12>11(11,12) 25>24 26>25 28>27(27,29)
SIR 28: 29>28(28,29)
SIR 29: 19>17 20>18 21>19() 22>19 23>17 24>20 25>21
SIR 30: 11>11 12>12
SIR 31: 23>23 24>22 32>31 33>32 34>32() 35>32
SIR 33: 20>19(19,20) 27>27 28>27(27,28) 29>28 31>31(31,32) 32>33 33>33
SIR 34: 19>16 20>16(16,17)
SIR 35: 3>3 5>3
SIR 36: 18>17(17,18) 19>18(18,19)
SIR 37: 12>11 13>12 14>13(13,14)
SIR 38: 7>7(7,8) 8>8 28>27(27,28) 36>37 37>37(37,38) 38>38
SIR 39: 18>17 19>18(18,19) 20>19(19,20) 22>23 26>27(22,27)
SIR 40: 4>4(4,5) 5>5
SIR 41: 25>25 26>25(25,26) 27>26(26,27) 28>28
SIR 42: 18>18 19>18(18,19)
SIR 43: 32>32 33>32 34>33
SIR 45: 8>8 9>8(8,9) 10>10(10,11) 11>11 12>12 13>13
SIR 47: 15>15(15,16) 16>16(16,17) 17>17(17,18)
SIR 48: 11>11 12>11 13>12(12,13)
SIR 50: 14>14(14,15) 15>15(15,16) 16>17 17>17
''',
  ('rso', 'vul'): '''
TOB 1: 1>1 2>2(1,2) 3>3
TOB 3: 11>13(11,13) 16>24(24,25) 17>25
TOB 5: 7>9 8>9() 9>10
TOB 6: 17>19 18>19(19,22)
TOB 7: 11>11(10,11,14)
TOB 8: 9>11 10>12
TOB 9: 1>1 2>3(1,3)
TOB 10: 11>11 12>13(11,12,13)
TOB 11: 6>8 7>8 11>14 12>15(14,15) 13>17(16,17) 14>17(17,19)
TOB 13: 16>21 17>22 18>22(22,23)
TOB 14: 8>12(12,13) 9>10(10,11) 10>12 11>11()
JDT 4: 13>15
JDT 8: 9>9 10>9 11>10
JDT 9: 7>9(6,9,10) 8>11(10,11)
JDT 10: 23>20(17,20)
JDT 11: 17>14(14,15) 18>15 19>15(15,16,17)
JDT 12: 7>6(6,7) 14>13(13,14)
JDT 13: 8>10 9>10(10,11) 10>12(11,12)
WIS 4: 8>8 9>8(8,9)
WIS 5: 23>24 24>24
WIS 6: 1>2 22>24 23>24 24>24
WIS 9: 18>18 19>19
WIS 10: 1>1(1,2) 2>2
WIS 19: 12>12 13>13
SIR 1: 2>2 3>2(2,3) 9>10 10>10 13>13(13,19) 14>14(14,15) 25>31(26,31,32)
SIR 2: 10>11(11,12)
SIR 7: 17>19 19>19 33>33(33,34) 34>34(34,35)
SIR 10: 22>23 23>23
SIR 11: 12>12 13>13
SIR 13: 16>16 17>17 18>18
SIR 15: 3>3 4>3(3,4) 5>4(4,5) 15>16
SIR 16: 20>20 21>21(21,22) 22>22
SIR 17: 1>1(1,2) 3>2(1,2) 11>11 12>11(11,12) 28>29 29>29
SIR 19: 16>16 17>16(16,17) 18>17(17,18)
SIR 20: 1>1 2>4 3>4 16>17(17,18) 17>18
SIR 22: 9>10 10>11(11,12) 19>21 20>22(22,23)
SIR 23: 26>27 27>28 28>28
SIR 24: 10>14 11>14(14,15) 12>15
SIR 25: 13>13 14>14(14,15)
SIR 26: 14>15 15>15 20>21 21>21
SIR 27: 25>26 26>26
SIR 28: 6>6(6,7) 7>8 8>9 9>10 10>11 11>12 12>12 24>25 25>26 27>28 28>29
SIR 28: 29>29(28,29)
SIR 29: 17>19(19,23) 18>20 19>22 20>24 21>25
SIR 30: 11>11 12>12
SIR 31: 22>24 23>23 31>32 32>33(33,35)
SIR 33: 19>20 20>20 27>27(27,28) 28>28(28,29) 31>31 32>31 33>32(32,33)
SIR 34: 16>19(19,20) 17>20
SIR 35: 3>5(3,5)
SIR 36: 17>18 18>18(18,19) 19>19
SIR 37: 11>12 12>13 13>14 14>14
SIR 38: 7>7 8>7(7,8) 27>28 28>28 37>36(36,37) 38>38(37,38)
SIR 39: 17>18 18>19 19>19(19,20) 20>20 22>26 23>22 27>26
SIR 40: 4>4 5>4(4,5)
SIR 41: 25>25(25,26) 26>27(26,27) 27>27 28>28
SIR 42: 18>18(18,19) 19>19
SIR 43: 32>32(32,33) 33>34
SIR 45: 8>8(8,9) 9>9 10>10 11>11(10,11) 12>12 13>13
SIR 47: 15>15 16>15(15,16) 17>16(16,17) 18>17
SIR 48: 11>11(11,12) 12>13 13>13
SIR 50: 14>14 15>15(14,15) 16>15 17>16(16,17)
''',
  ('greekalt', 'rso'): '''
TOB 7: 10>11 11>11 14>11
JDT 4: 14>13
SIR 29: 18>17 19>18 20>19() 21>19 22>17 23>20 24>21
''',
  ('rso', 'greekalt'): '''
TOB 7: 11>11(10,11,14)
JDT 4: 13>14
SIR 29: 17>18(18,22) 18>19 19>21 20>23 21>24
''',
  ('greekalt', 'vul'): '''
TOB 7: 3>3 4>3 5>4 6>5 7>6(6,7) 8>8 9>9 10>10 11>11 12>12 13>13 14>14
TOB 7: 15>15 16>16 17>17 18>18 19>19 20>20
JDT 4: 5>5(5,6) 6>7 7>8 8>9 9>10 10>11 11>12 12>13 13>14 14>15 15>16 16>17
SIR 29: 16>16(16,17) 17>18 18>19 19>20 20>21 21>22 22>23 23>24 24>25 25>26
SIR 29: 26>27 27>28 28>29 29>30 30>31 31>32 32>33 33>34 34>35
''',
  ('vul', 'greekalt'): '''
TOB 7: 3>3(3,4) 4>5 5>6 6>7 7>7 8>8 9>9 10>10 11>11 12>12 13>13 14>14
TOB 7: 15>15 16>16 17>17 18>18 19>19 20>20
JDT 4: 5>5 6>5 7>6 8>7 9>8 10>9 11>10 12>11 13>12 14>13 15>14 16>15 17>16
SIR 29: 16>16 17>16 18>17 19>18 20>19 21>20 22>21 23>22 24>23 25>24 26>25
SIR 29: 27>26 28>27 29>28 30>29 31>30 32>31 33>32 34>33 35>34
''',
  ('lxx', 'rso'): '''
PRO 18: 8>8
''',
  ('rso', 'lxx'): '''
PRO 18: 8>8
''',
  ('eng', 'rso'): '''
SIR 20: 2>1 3>2(2,3)
''',
  ('rso', 'eng'): '''
SIR 20: 1>2 2>3 3>3
''',
};

/// Прочие места, которые общий счёт уводил в чужой стих: по строке на место,
/// с его словами.
const reached = <(String, String, String, String)>[
  // «Имеет и скипетр», «имеет меч», «как разбитый сосуд».
  ('rso', 'LJE 1:13', 'vul', 'BAR 6:13'),
  ('rso', 'LJE 1:14', 'vul', 'BAR 6:14'),
  ('rso', 'LJE 1:15', 'vul', 'BAR 6:15'),
  ('vul', 'BAR 6:13', 'rso', 'LJE 1:13'),
  ('vul', 'BAR 6:14', 'rso', 'BAR 6:14'),
  // «Иди с миром».
  ('eng', '1SA 20:42', 'vul', '1SA 20:42'),
  ('eng', '1SA 20:42', 'rsc', '1SA 20:42'),
  ('eng', '1SA 20:42', 'org', '1SA 20:42'),
  ('eng', '1SA 20:42', 'lxx', '1SA 20:42'),
  ('vul', '1SA 20:43', 'eng', '1SA 20:42'),
  ('org', '1SA 21:1', 'eng', '1SA 20:42'),
  // Раб — «как брат»; «если обидишь его».
  ('eng', 'SIR 33:31', 'vul', 'SIR 33:31'),
  ('vul', 'SIR 33:31', 'eng', 'SIR 33:30'),
  ('vul', 'SIR 33:32', 'eng', 'SIR 33:31'),
  ('vul', 'SIR 33:32', 'org', 'SIR 33:33'),
  ('org', 'SIR 33:32', 'vul', 'SIR 33:31'),
  ('greek', 'SIR 30:40', 'vul', 'SIR 33:31'),
  ('greekalt', 'SIR 33:30', 'vul', 'SIR 33:31'),
  ('greekalt', 'SIR 33:31', 'vul', 'SIR 33:32'),
  ('rsc', 'SIR 33:31', 'vul', 'SIR 33:31'),
  // Начало стиха — раньше стиха с тем же номером.
  ('org', 'EXO 35:19', 'greekalt', 'EXO 35:18'),
  ('vul', 'LEV 6:9', 'greekalt', 'LEV 6:8'),
  ('org', 'LEV 8:30', 'greek', 'LEV 8:29'),
  ('org', 'NUM 15:18', 'vul', 'NUM 15:17'),
  ('rsc', 'NUM 27:8', 'greek', 'NUM 27:7'),
  ('rso', 'PSA 12:3', 'vul', 'PSA 12:2'),
  ('rsc', 'SNG 7:1', 'vul', 'SNG 6:12'),
  ('vul', 'TOB 6:6', 'org', 'TOB 6:5'),
  ('eng', 'TOB 8:9', 'greek', 'TOB 8:9'),
  ('vul', 'TOB 13:12', 'greekalt', 'TOB 13:11'),
  ('rso', 'JDT 6:21', 'vul', 'JDT 6:19'),
  ('org', 'JDT 12:14', 'vul', 'JDT 12:13'),
  ('org', 'SIR 1:9', 'rso', 'SIR 1:8'),
  ('eng', 'SIR 7:31', 'vul', 'SIR 7:33'),
  ('lxx', 'SIR 11:21', 'rso', 'SIR 11:20'),
  ('org', 'SIR 12:16', 'vul', 'SIR 12:15'),
  ('org', 'SIR 16:3', 'vul', 'SIR 16:2'),
  ('eng', 'SIR 16:17', 'vul', 'SIR 16:16'),
  ('greek', 'SIR 16:15', 'vul', 'SIR 16:16'),
  ('greek', 'SIR 18:11', 'rso', 'SIR 18:10'),
  ('org', 'SIR 18:13', 'rso', 'SIR 18:12'),
  ('greek', 'SIR 20:3', 'vul', 'SIR 20:2'),
  ('greekalt', 'SIR 22:11', 'vul', 'SIR 22:10'),
  ('org', 'SIR 22:13', 'rso', 'SIR 22:12'),
  ('lxx', 'SIR 23:9', 'rso', 'SIR 23:8'),
  ('greekalt', 'SIR 33:16', 'rso', 'SIR 33:15'),
  ('org', 'SIR 33:20', 'rso', 'SIR 33:19'),
  ('eng', 'SIR 41:16', 'vul', 'SIR 41:19'),
  ('greek', 'SIR 42:1', 'eng', 'SIR 41:23'),
  ('greek', 'SIR 42:1', 'rso', 'SIR 41:29'),
  ('org', 'SIR 44:17', 'rso', 'SIR 44:16'),
  ('org', 'SIR 45:1', 'vul', 'SIR 44:27'),
  // «Ego Nabuchodonosor quietus eram in domo mea».
  ('eng', 'DAN 4:4', 'vul', 'DAN 4:1'),
  ('vul', 'DAN 4:1', 'eng', 'DAN 4:4'),
  ('eng', 'DAN 4:37', 'vul', 'DAN 4:34'),
  // «Дарий Мидянин принял царство» — 5:31, дальше глава 6.
  ('eng', 'DAN 6:1', 'lxx', 'DAN 6:2'),
  ('rso', 'DAN 6:1', 'lxx', 'DAN 6:2'),
  // «Чтобы приносить жертвы Господу».
  ('eng', '1ES 1:11', 'rso', '1ES 1:11'),
  ('rso', '1ES 1:11', 'eng', '1ES 1:11'),
  ('eng', '1ES 6:9', 'vul', '1ES 6:9'),
  // «О мужи! не сильны ли женщины?»
  ('rso', '1ES 4:34', 'vul', '1ES 4:33'),
  // «И перестала она плакать».
  ('eng', 'TOB 5:22', 'rso', 'TOB 6:1'),
  ('rso', 'TOB 6:1', 'eng', 'TOB 5:22'),
  // «Знаете ли вы Товита, брата нашего?» У Douay-Rheims стихом дальше.
  ('eng', 'TOB 7:4', 'vul', 'TOB 7:4'),
  ('vul', 'TOB 7:4', 'eng', 'TOB 7:4'),
  ('rso', 'TOB 7:4', 'greekalt', 'TOB 7:5'),
  ('greekalt', 'TOB 7:5', 'rso', 'TOB 7:4'),
  // «И поцеловал его, и заплакал».
  ('vul', 'TOB 7:6', 'rso', 'TOB 7:6'),
  // «Великая слава — следовать Господу».
  ('eng', 'SIR 23:28', 'rso', 'SIR 23:37'),
  ('eng', 'SIR 36:2', 'rso', 'SIR 36:2'),
  ('eng', 'SIR 41:20', 'rso', 'SIR 41:25'),
  // «Как хорошо обличённому показать раскаяние».
  ('eng', 'SIR 20:3', 'vul', 'SIR 20:4'),
  ('vul', 'SIR 20:4', 'eng', 'SIR 20:3'),
  // «Красоте белизны его удивляется глаз».
  ('eng', 'SIR 43:18', 'rso', 'SIR 43:20'),
  // Заглавие письма.
  ('eng', 'BAR 6:1', 'rso', 'LJE 1:1'),
  // «Седекия, царь Иудейский, не избегнет от рук Халдеев».
  ('rso', 'JER 32:4', 'lxx', 'JER 39:4'),
  ('lxx', 'JER 39:4', 'rso', 'JER 32:4'),
  // «Наведу на землю ту все слова Мои».
  ('rso', 'JER 25:13', 'lxx', 'JER 25:13'),
  ('lxx', 'JER 25:13', 'eng', 'JER 25:13'),
  // «Израильтяне взяли их хлеба, а Господа не вопросили».
  ('rso', 'JOS 9:14', 'lxx', 'JOS 9:20'),
  ('lxx', 'DAN 6:1', 'eng', 'DAN 5:31'),
  ('lxx', 'DAN 6:1', 'rso', 'DAN 5:31'),
  // Священные одежды.
  ('rso', 'EXO 39:2', 'lxx', 'EXO 36:9'),
  // «Господь сказал, что Он благоволит обитать во мгле».
  ('rso', '1KI 8:12', 'greek', '1KI 8:53'),
  // «По милости Господа мы не исчезли».
  ('rso', 'LAM 3:22', 'greek', 'LAM 3:21'),
  // «Самаия Гаваонитянин».
  ('eng', '1CH 12:4', 'org', '1CH 12:4'),
  ('org', '1CH 12:5', 'eng', '1CH 12:4'),
  // «На Господа уповаю» LXX2012: надписание у Вульгаты — отдельный стих.
  ('vul', 'PSA 10:2', 'greekalt', 'PSA 10:1'),
  ('vul', 'PSA 10:1', 'greekalt', 'PSA 10:1'),
  ('greekalt', 'PSA 10:2', 'vul', 'PSA 10:2'),
  // «Перстни и ожерелья», Ис 3.
  ('greekalt', 'ISA 3:21', 'org', 'ISA 3:22'),
  // Ковчег и смарагды скинии.
  ('greekalt', 'EXO 35:12', 'lxx', 'EXO 35:12'),
  ('greekalt', 'EXO 35:14', 'lxx', 'EXO 35:12'),
  ('lxx', 'EXO 35:12', 'greekalt', 'EXO 35:11'),
  // «Познаем, будем стремиться познать Господа».
  ('greekalt', 'HOS 6:3', 'vul', 'HOS 6:3'),
  ('greekalt', 'HOS 6:4', 'vul', 'HOS 6:3'),
  ('eng', 'HOS 6:3', 'vul', 'HOS 6:3'),
  ('eng', 'HOS 6:2', 'vul', 'HOS 6:3'),
  ('vul', 'HOS 6:4', 'eng', 'HOS 6:4'),
  // «И перестала она плакать».
  ('vul', 'TOB 5:28', 'org', 'TOB 5:23'),
  ('eng', 'TOB 5:22', 'org', 'TOB 5:23'),
  ('org', 'TOB 5:22', 'eng', 'TOB 5:21'),
  // «Отец считает дни».
  ('greek', 'TOB 9:3', 'vul', 'TOB 9:4'),
  ('greek', 'TOB 9:3', 'eng', 'TOB 9:4'),
  // Проводы у Рагуила.
  ('org', 'TOB 10:14', 'rso', 'TOB 10:13'),
  ('rso', 'TOB 10:13', 'org', 'TOB 10:14'),
  ('org', 'TOB 10:14', 'greekalt', 'TOB 10:14'),
  // «Отец бросился ему на шею».
  ('vul', 'TOB 11:17', 'greek', 'TOB 11:14'),
  ('greek', 'TOB 11:14', 'vul', 'TOB 11:16'),
  ('greek', 'TOB 11:13', 'engalt', 'TOB 11:14'),
  // Уста и хлеб праздности у Брентона стоят в обратном порядке.
  ('greek', 'PRO 31:26', 'eng', 'PRO 31:27'),
  ('greek', 'PRO 31:27', 'eng', 'PRO 31:26'),
  ('eng', 'PRO 31:26', 'greek', 'PRO 31:27'),
  ('rsc', 'PRO 31:27', 'greek', 'PRO 31:26'),
  ('engalt', 'PRO 31:26', 'eng', 'PRO 31:27'),
  ('eng', 'PRO 31:26', 'engalt', 'PRO 31:27'),
  ('engalt', 'PRO 31:27', 'greek', 'PRO 31:27'),
  ('greekalt', 'PRO 29:28', 'eng', 'PRO 31:26'),
  ('eng', 'PRO 31:26', 'greekalt', 'PRO 29:28'),
  ('eng', 'PRO 31:28', 'greekalt', 'PRO 29:28'),
  ('greek', 'PRO 31:27', 'greekalt', 'PRO 29:28'),
  // То же место у изданий, которые делят его по-своему.
  ('engalt', 'TOB 11:1', 'org', 'TOB 10:14'),
  ('engalt2', 'TOB 10:14', 'rso', 'TOB 10:13'),
  ('rso', 'TOB 10:13', 'engalt2', 'TOB 10:14'),
  ('engalt', 'TOB 11:14', 'vul', 'TOB 11:17'),
  ('vul', 'TOB 11:13', 'engalt', 'TOB 11:12'),
  ('rso', 'TOB 11:12', 'engalt2', 'TOB 11:12'),
  ('rso', 'TOB 11:12', 'engalt', 'TOB 11:12'),
  ('greek', 'TOB 11:12', 'vul', 'TOB 11:14'),
  ('greekalt', 'TOB 11:12', 'vul', 'TOB 11:14'),
  // «Похорони меня», «на какой дороге», «царь вошёл в храм Вила».
  ('rso', 'TOB 14:10', 'greekalt', 'TOB 14:10'),
  ('rso', 'TOB 14:10', 'engalt', 'TOB 14:10'),
  ('engalt', 'SIR 33:33', 'vul', 'SIR 33:33'),
  ('vul', 'SIR 33:32', 'engalt', 'SIR 33:32'),
  ('lxx', 'DAN 14:10', 'rso', 'DAN 14:11'),
  ('rso', 'DAN 14:11', 'lxx', 'DAN 14:10'),
  // Нидерландская Библия 1939 года: клятва, душа горячая, стыд.
  ('rso', 'SIR 23:8', 'engalt', 'SIR 23:9'),
  ('rso', 'SIR 23:21', 'engalt', 'SIR 23:17'),
  ('engalt', 'SIR 41:16', 'vul', 'SIR 41:19'),
  ('vul', 'SIR 33:20', 'rsc', 'SIR 33:19'),
  ('org', 'SIR 33:20', 'rsc', 'SIR 33:19'),
  ('lxx', 'SIR 33:20', 'rsc', 'SIR 33:19'),
  // Похороны Товита и наказ идти из Ниневии.
  ('vul', 'TOB 14:12', 'org', 'TOB 14:9'),
  ('org', 'TOB 14:8', 'vul', 'TOB 14:12'),
  ('vul', 'TOB 14:13', 'org', 'TOB 14:8'),
  // «Стыдитесь», Сир 41.
  ('greekalt', 'SIR 41:20', 'vul', 'SIR 41:24'),
  ('vul', 'SIR 41:23', 'greekalt', 'SIR 41:19'),
  ('greekalt', 'SIR 41:24', 'vul', 'SIR 41:27'),
  ('vul', 'SIR 41:28', 'greekalt', 'SIR 41:25'),
  ('greekalt', 'SIR 41:20', 'rso', 'SIR 41:24'),
  ('greekalt', 'SIR 41:25', 'rso', 'SIR 41:28'),
  ('rso', 'SIR 41:29', 'greekalt', 'SIR 41:26'),
  // «Горшечник» и «все дела Всевышнего», Сир 33.
  ('vul', 'SIR 33:28', 'org', 'SIR 33:27'),
  ('org', 'SIR 33:28', 'vul', 'SIR 33:28'),
  // Праведные Сираха: вставки Вульгаты остаются на своём месте.
  ('eng', 'SIR 15:4', 'vul', 'SIR 15:4'),
  ('eng', 'SIR 44:20', 'vul', 'SIR 44:20'),
  // Свои стихи Септуагинты 2012 года в английском счёте.
  ('eng', 'SIR 44:24', 'vul', 'SIR 44:27'),
  ('eng', 'SIR 44:24', 'rso', 'SIR 44:27'),
  ('eng', 'JOS 5:16', 'rso', 'JOS 5:15'),
  ('eng', 'JOS 5:16', 'rsc', 'JOS 5:15'),
  ('vul', 'SIR 44:27', 'eng', 'SIR 45:1'),
  ('rso', 'SIR 44:27', 'eng', 'SIR 45:1'),
  ('rso', 'JOS 5:15', 'eng', 'JOS 5:15'),
  ('eng', 'SIR 47:24', 'vul', 'SIR 47:29'),
  ('eng', 'SIR 25:11', 'vul', 'SIR 25:14'),
  ('vul', 'SIR 3:28', 'rso', 'SIR 3:26'),
  ('greek', 'SIR 17:8', 'engalt', 'SIR 17:9'),
  ('org', 'SIR 35:12', 'rso', 'SIR 35:12'),
  // «И восхвалят святое имя Его».
  ('rso', 'SIR 17:8', 'org', 'SIR 17:10'),
  ('org', 'SIR 17:10', 'rso', 'SIR 17:8'),
  // Письмо Иеремии: пыль в глазах идолов и прохожий.
  ('vul', 'BAR 6:16', 'greek', 'BAR 6:16'),
  ('vul', 'BAR 6:43', 'greek', 'BAR 6:43'),
  ('rso', 'LJE 1:43', 'greek', 'BAR 6:43'),
  ('greek', 'BAR 6:43', 'rso', 'LJE 1:43'),
  // «Сыны Израилевы пошли каждый в своё место», Нав 24.
  ('greek', 'JOS 24:34', 'rso', 'JOS 24:35'),
  ('greek', 'JOS 24:33', 'rso', 'JOS 24:33'),
  ('rso', 'JOS 24:34', 'greek', 'JOS 24:33'),
  ('rso', 'JOS 24:36', 'greek', 'JOS 24:34'),
  // Слова царя о Боге Данииловом.
  ('vul', 'DAN 14:42', 'greekalt', 'DAN 14:42'),
  ('greekalt', 'DAN 14:42', 'vul', 'DAN 14:42'),
];

void main() {
  final vs = Versification.standard;

  VerseRef at(String place) {
    final [code, chapter, verse] = place.split(RegExp('[ :]'));

    return VerseRef(
      BookCatalog.numberOfCode(code)!,
      int.parse(chapter),
      int.parse(verse),
    );
  }

  // Куда открывается стих: прямой путь, тот же номер того же места канона
  // или сам канон — в этом порядке, как у приложения. Английское место —
  // и есть место канона.
  VerseRef opens(VerseRef ref, VerseScheme from, VerseScheme to) {
    final canonical = vs.toCanonical(ref, from);
    final kept =
        from != VerseScheme.eng &&
        ref.verse <= (vs.lastVerses(to, ref.book)[ref.chapter] ?? 0) &&
        vs.toCanonical(ref, to) == canonical;

    return vs.between(ref, from, to) ??
        (kept ? ref : vs.fromCanonical(canonical, to));
  }

  named.forEach((pair, text) {
    final from = VerseScheme.values.byName(pair.$1);
    final to = VerseScheme.values.byName(pair.$2);

    test('$pair: every named verse opens and shares its own text', () {
      for (final line in text.trim().split('\n')) {
        final [chapter, verses] = line.split(': ');
        for (final verse in verses.split(' ')) {
          final [number, place, ...links] = verse.split(RegExp('[>()]'));
          final shared = links.isEmpty ? place : links.first;
          final ref = at('$chapter:$number');
          final reason = '$pair $chapter:$number';

          expect(
            vs.between(ref, from, to),
            at('$chapter:$place'),
            reason: reason,
          );
          expect(vs.versesIn(ref, from, to), [
            if (shared.isNotEmpty)
              for (final link in shared.split(',')) at('$chapter:$link'),
          ], reason: reason);
        }
      }
    });
  });

  // Второй, обратный ключ молча не прочли бы.
  test('a pair of schemes is named once', () {
    expect({
      for (final (from, to) in namedVrs.keys)
        if (namedVrs.containsKey((to, from))) '$from $to',
    }, isEmpty);
  });

  // Канон сводит слова царя в 14:41, а издания держат их своим стихом.
  test('the words of the king keep their own verse', () {
    final words = at('DAN 14:42');
    for (final (from, to) in const [
      (VerseScheme.vul, VerseScheme.greekalt),
      (VerseScheme.greekalt, VerseScheme.vul),
    ]) {
      expect(vs.between(words, from, to), words);
      expect(vs.versesIn(words, from, to), [words]);
    }
  });

  // У LXX2012 под номером 29:1 — пророчество о филистимлянах, а письмо
  // пленникам — глава 36.
  test('a chapter of its own scheme does not take a verse by its number', () {
    final jeremiah = BookCatalog.numberOfCode('JER')!;
    final lxx2012 = BookSchemes(
      schemes: {jeremiah: VerseScheme.lxx},
      chapters: {
        jeremiah: const {29: VerseScheme.greekalt},
      },
      lastVerses: {
        jeremiah: const {29: 7, 36: 32},
      },
    );
    expect(vs.fromCanonicalIn(at('JER 29:1'), lxx2012), at('JER 36:1'));
  });

  test('a verse opens its own words', () {
    for (final (from, place, to, there) in reached) {
      expect(
        opens(
          at(place),
          VerseScheme.values.byName(from),
          VerseScheme.values.byName(to),
        ),
        at(there),
        reason: '$from $place → $to',
      );
    }
  });

  test('no verse opens a verse of other words while one with its own '
      'exists', () {
    // У Даниила схемы `lxx` длин нет нарочно (`lxx_daniel_vrs.dart`), а главы
    // считает его код `DAG`.
    const daniel = {
      1: 21,
      2: 49,
      3: 97,
      4: 37,
      5: 30,
      6: 29,
      7: 28,
      8: 27,
      9: 27,
      10: 21,
      11: 45,
      12: 13,
    };
    Map<int, int> lasts(VerseScheme scheme, int book) =>
        scheme == VerseScheme.lxx && BookCatalog.codeOf(book) == 'DAN'
        ? daniel
        : vs.lastVerses(scheme, book);
    // Главы, о которых схема молчит: `rsc` держит из неканонических книг
    // только те, что есть у отдельных изданий.
    bool known(VerseScheme scheme, VerseRef place) => scheme == VerseScheme.rsc
        ? lasts(scheme, place.book).containsKey(place.chapter)
        : lasts(scheme, place.book).isNotEmpty;
    final missed = <String>{};
    for (final from in VerseScheme.values) {
      for (final to in VerseScheme.values) {
        for (final BookInfo(number: book) in BookCatalog.all) {
          if (from == to) {
            continue;
          }
          for (final MapEntry(key: chapter, value: last) in lasts(
            from,
            book,
          ).entries) {
            for (var number = 1; number <= last; number++) {
              final ref = VerseRef(book, chapter, number);
              final place = opens(ref, from, to);
              final links = vs.versesIn(ref, from, to);
              // Начало псалма, другая книга с тем же текстом и схема,
              // которая о книге молчит, — не чужой стих.
              if (place.verse == 0 ||
                  links.every((link) => link.book != place.book) ||
                  !known(to, place) ||
                  links.contains(place)) {
                continue;
              }
              missed.add(
                '${from.name} ${to.name} ${BookCatalog.codeOf(book)} '
                '$chapter:$number',
              );
            }
          }
        }
      }
    }

    // Счёт `greek` держит только главу 21 греческой каталога, а начало стиха
    // KJV — ещё в двадцатой, которую она считает как все: отсюда место уводят
    // в неё, хотя с ней он связан другой схемой.
    expect(missed, {'eng greek 1SA 20:42'});
  });
}
