/// How far the sea lies under the surface that satellites measure heights from.
///
/// That surface is an ellipsoid, as smooth as an egg, and the sea does not
/// follow it. In Ladakh it lies some 25 m lower, at Kanyakumari nearly 100 m. So
/// a phone on the beach at Gokarna says 85 m below zero. iPhones put that right
/// by themselves. Android does it on some phones and not on others, without
/// saying so, and the app does it for all of them.
abstract final class SeaLevel {
  /// What to add to a height above the ellipsoid to have it above the sea, in
  /// metres. Right to within 3 m. 0 away from India, where nothing is known.
  static double under(double lat, double lng) {
    final down = (_north - lat) / _step, along = (lng - _west) / _step;
    final row = down.floor(), column = along.floor();
    if (row < 0 || row + 1 >= _rows.length || column < 0 || column + 1 >= _rows.first.length) {
      return 0;
    }
    double metres(int row, int column) => _rows[row].codeUnitAt(column) - _zero;
    final a = down - row, b = along - column;
    return (metres(row, column) * (1 - b) + metres(row, column + 1) * b) * (1 - a) +
        (metres(row + 1, column) * (1 - b) + metres(row + 1, column + 1) * b) * a;
  }

  static const _north = 38.0, _west = 68.0, _step = .5;
  static const _zero = 20.0;

  /// Every half degree, from 38° N, 68° E in the top left corner to 6° N, 98° E.
  /// One character for each place: its code less [_zero] is the depth in metres.
  /// From the Earth Gravitational Model 1996 by NASA and NIMA, which is in the
  /// public domain.
  static const _rows = [
    r'?@@@=854220/01235;BFHIIJJJJKKLLLLLLLKHECA?@BDGJMOPPPNLIFDDCCC',
    r'@ABA=85310/./02336;?BEGIJJJIIIJJIHFDA?>>>?ACCDEHKNOPONLIGFFED',
    r'@AA>;753211013310/0369>BDFGGGGGEB@><;<>>>?@BBBBDFILMNNMLJJJHF',
    r';==9533333334530-**+-/37:<?@><;::999::;;<=>?@@AACDEGIJJJJIIIG',
    r'47741/0322223320.*)+,--02356544568899:::;<==>>??@@AABCDCCCDDC',
    r'02210/143221220/.,))***+-..02456678889::;;<==>>>???@@@@??????',
    r'-/1345799874440//-+****+-..012455678899::;;<<===>>????>>>>>>=',
    r',.159;>@A?=:863/.-,+*)+,.../1234456678899:;;;<<===>>>>>>===<<',
    r'+.037:>BDC@=:640-,-,+*,,-../0223456667889:::;;;<<========<<;;',
    r',.038;>BEECA=973/-,++*,,-/00112344556778899:::::;<<<<<<==<<;:',
    r'./149>ACCCCCA?<963/+++,--./01223344456678899::::::;;;<<<<<<;9',
    r'./25:?AAAAABBBB@<83-,,,,--./1222334455667899999::::;;;;<<<;:9',
    r'.037<@A@???@@ABDB>710/-,,-./011123334456789999999:::::;;;;;99',
    r'.146;ACBA@??@ABDDB<750-,,,-./01122223346678888899999:::::;:98',
    r'.1349ADDCBA@@ABCDC@<83,)*,,-./0112233334566778888898899::9998',
    r'/2349AEEDCBBAABCDEDA>8/(),+,--.///122333455677777787899:99887',
    r'6656;BEFEDCCBBBCDEFFDA;7751/--.///01222234566677766778:;:9887',
    r'=;88>DFFFEDCCBCDEFGHIIIGEA:40.-.0001222345666766655556<?=;987',
    r'>=;<AEFFEDDDCCCDEFGIKLMMKID@<7653111222234566555443224<C@=<:9',
    r'?>>?BDEEDDCCCBCDEFHJLNPQRQOLGB@?;951//0122332222223213<DB>=::',
    r'@?>@ABDCCCCCBBCCDFIKLNPQSTSRNLKIIGA;511210122433216<=@DHEA><<',
    r'A@?@ABBBAABCCCCCEGIKLNPRSUVVUUUSSQNJC;986412598641:DIMMLHCA@@',
    r'A@?@AAAA@@BCDDCDFHJKMOPRSTVVWWWWWVUSOJGECA=<=?>=>=CILNLIGDBA@',
    r'@@AAAAA@@ACCDCDFHJKLMOPRSTTUVWXXXWWVUSQNLJHFDDDDFHKMOOJEEECB?',
    r'@AAAAAAABCDDDCEHIJKLMNOPQRRSTUVVVVUUTSRPNKIHFEEEDEIKKJHEEDB@>',
    r'@ABBAAABCDEDCDGIJJJKLNOPQQQRRSTTUTTSSRQOMKJIHFEEDDEGFFFFECA><',
    r'@BBBBABCDDEDDFHHJJJKLNOOPPPPPQRRRRRQQPONLKKKJIIIHHGFFFGFECB?=',
    r'ABCCCCDEEEFFFHIIJJKKLMNOOOOOOPPQPPONNNMLLLLKKKLLLLJHFGGFDDB?>',
    r'BCDDDEEFGGHHIIJKKJKLLMNNNNOOOOOONNMLLLKKLLLLKKKKKJHFGGGFEDB@?',
    r'DEEEFGGIIJJKKKKLLKKMNNOOONOPPPONMLLLLLLLMLLLLKKJJIGFGGGFEDA??',
    r'FGGGHHIJKKLMMLLMMNNNOPPONNOOPPPNMLKLLLLMMMLLLKKJJHGFGHGFDB@??',
    r'HHIIIJKLMMNONNNOOPOOPPONOOOPQQQPONMLMMNNMMLLLKKKJHGFGHGFDB@@>',
    r'JJJJJKLMNOPPPPPQQQPPOOPPPQQRRRRQPONNNNOONMMMMLLKJHGFGIGFDA@?>',
    r'LKKKKLMNNPPQQQQQQQQQQRRRSSSTSSSRQPOOOPPPONMMMMMLKIHFHJHFCA@>>',
    r'NNMLMNOPQQRSSSSSSSSSTTTTUUUUTTTSRQPPPQRQONNMMMLLJIHGGJHFDA?>>',
    r'PQPNOQRSSSTUTUUUUUUUVVVVVVVVUUUTRRQQRSSRPNNNMMLKJIIHGIHEDB@>>',
    r'QSSQQSTUUUVWVVWWWWWXXXXXXWWVUUUTSSSSTTTTRQQPPNMLKIIHFGGFDB@?>',
    r'RUUSRTVWWVXYXXYYZZZZZZZ[ZYYWVVUUUUUUVWWVUTSSRPOONLJHFEFFEA@?>',
    r'SUWWUUWXYXY[ZZZ[[\\\[[\\\[ZYXVUVWWXYZYXXWVUTSQPPPOMJGEEFDB@?=',
    r'TVXZYXXYZ[\]\\]]]]]]]]]^^^]\[XWYY[\]\[ZYXWVUSQPPPONLHDEEDB@?=',
    r'VWY[\[Z[[\__^^_____________^\ZZ[\^``^\[ZYXWUSQPOOOOMKGFFDB@?>',
    r'XY[\^_^]]^aa````aaaaaaaaaa`^]]]^`bcb`^\[ZYWUSQPPOPPOMIGFDBA?=',
    r'[[\]_aaa``acbaaabcccccdddba`_`bcdddca_]\[YWUSRQPPPPPNJGFDB@?=',
    r']]^_`bccbbbdccccddeffffgfdcccdfgffedb`^][ZWUTRQPPPQPMJGECB@>=',
    r'^__`bcdddddedddeefghihiigfeefghhgfedb`_^\ZXVTRQPPPQPLIGECB@=<',
    r'_`abcdefffeffffffghijkkjihhijjiihgfdca`^\ZYWTRQPPQRPLIFDBA?=<',
    r'`bcdeffghhgghhgghhijkllkklllmlkihhgecb`_\[YVTRQPPRRPLIFECA?=;',
    r'acdefgghiihhijiiihijklmmmnnnnmkjjjifdba_][YVTSRQQRQPMIFDCA?=;',
    r'bcefghhijkkijllkjiijklmnnopoomlkjkjgdca_][YVUSRQRQPQOIGDB@><:',
    r'cefgiijjkklklnnlkjiiiklnppqponmkkkjheca_][YWUSRRRPPROIGEC@><;',
    r'dfghjjkkllmnmnonljjjkkmopqqqponlkjjifdb`][XWUSRSRPQRMHFEC@=;:',
    r'eghiklllmmopononllllmnooprsrqpomlkjigeb`^[XVTSSTSPRPKGEDC@<:9',
    r'fhijlmmmnopqqpoonmmnooooqtttsqpnmkkigec`^[YVTSSTRQROJGEDB?;98',
    r'ghjkmnnnopqrrqqqqoopqpopquvutrqonlkjgec`^[XVTSTTRQRMIGECA>:87',
    r'hiklnnooppqrssrqpprrrrqpruwvtsqpnmljhec`^[XVTSSSQRSNIGDB@=:76',
    r'ijlmnopppqrstutrqrsrssrrsuwvutrpomlkheca^[XUTSSRQRTOIFCB@<975',
    r'iklnopqqrrstuuutstsrsssstuvwutsqonljhec`^[XUSRSRQRTPIEBA>;854',
    r'jlmnpqrrssstvvvussttttttutuvvusrpnljhfc`^[WTSRRQPQRPIDA@=:742',
    r'klnopqrststuvwwvtttuuuuttssuvusrpnljhfb`]ZWTRQQPOPQNGC@?;8641',
    r'kmnpqrstttuvwwxwvuuvvwvutsrsutsrpnljhfb`]ZWTRQPPOOPKFB@>97520',
    r'lmopqrstttuvwxxxxvuwwxxvtsrrstsrpoljhfb`]ZWTRPNNNOPKEA?<8641/',
    r'lnoprsstttuvwxxxywvwyzzwtrrrstsrqpmkifc`]ZWTQOMMNOPLEA>;7631.',
    r'mnoprsttutuvxxxyyyyy{{{xuqqrsutsrpnkifca^ZWTPNLLNOOLFA>:7530-',
    r'mnoqrstuuuuvxxyyyzz{|||yvsrsuwutrqnkifca^ZWTPMKKMNMKHB=9642/,',
    r'lnoqrstuuuuvxxyyzzz{|~}{xvvwxxvusqnlifca]ZWTPMKJKLJIHB<8642.+',
  ];
}
