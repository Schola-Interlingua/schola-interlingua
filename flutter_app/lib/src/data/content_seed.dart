import '../models/content_models.dart';

const Map<String, ReadingContent> readingContent = <String, ReadingContent>{
  'mi-familia': ReadingContent(
    slug: 'mi-familia',
    title: 'Mi familia',
    imageAsset: 'assets/images/course/lectura-mi-familia.webp',
    paragraphs: <String>[
      'Mi familia es parve, ma multo unite. Nos habita in un casa in le suburbios de un citate tranquille. In mi familia, il ha quatro personas: mi patre, mi matre, mi soror minor e io.',
      'Mi patre labora como medico in un hospital local. Ille es un homine intelligente e dedicate, qui ama su profession e cura ben su patientes. Cata die, ille reveni tarde del labor, ma ille trova sempre tempore pro parlar con nos e narrar historias amusante.',
      'Mi matre es un femina ben organisate e creative. Illa es un inseniante in un schola primari. Illa ama inseniar le infantes e sempre ha ideas nove pro facer le lectiones interessante. In le casa, illa prepara repastos delicate e decora le ambiente con flores e colores vivide.',
      'Mi soror ha dece annos. Illa es curiose, energic e multo loquace. Illa ama leger libros de aventuras, jocar con su amicas e scriber historias imaginari. Illa vole devenir scriptrice in le futuro. Quando nos ha tempore libere, nos joca insimul o guarda filmes.',
      'Io es le primogenite. Io ha dece-septe annos e studia in le lyceo. Mi materias favorite es historia e linguas. Io ha un interesse special in interlingua, proque es un lingua que nos uni con multe culturas e es facile a apprender.',
    ],
  ),
};

const Map<String, AppendixContent> appendixContent = <String, AppendixContent>{
  'grammatica': AppendixContent(
    slug: 'grammatica',
    title: 'Grammatica de Interlingua',
    sections: <AppendixSection>[
      AppendixSection(
        title: '1. Verbo',
        paragraphs: <String>[
          'Il ha tres typos de verbos in Interlingua: illos que termina in -ar, -er e -ir. Le conjugation es regular e non varia secundo le persona o le numero. Le terminationes principal es:',
          'Le verbos esser, haber e vader ha le formas breve es, ha e va. Es e ha se usa como auxiliares; va se usa pro exprimer le futuro proxime.',
        ],
        bullets: <String>[
          '-r (infinitivo): parlar, vider, audir',
          'Presente: retira le -r del infinitivo. Parlar → parla; vider → vide; audir → audi. Le forma non varia con le persona.',
          'Passato: retira -r e adde -va. Parlar → parlava; vider → videva; audir → audiva.',
          'Futuro: infinitivo + -a. Parlar → parlara; vider → videra.',
          'Conditional: infinitivo + -ea. Parlar → parlarea; vider → viderea.',
          'Participio passate regular: -ar → -ate, -er → -ite, -ir → -ite. Parlate, vidite, audite.',
          'Participio presente regular: -ar → -ante, -er → -ente, -ir → -iente. Parlante, vidente, audiente; certe verbos in -er usa -iente (p.ex. faciente).',
        ],
      ),
      AppendixSection(
        title: '2. Grados de adjectivos e adverbios',
        paragraphs: <String>[
          'On forma le comparativo e le superlativo anteponente plus o le plus al adjectivo o adverbio: plus grande, le plus grande, plus rapidemente.',
        ],
        bullets: <String>[
          '-issime: bellissime',
          '-issimo: fortissimo',
          'multo: multo rapide',
        ],
      ),
      AppendixSection(
        title: '3. Pronomines personal',
        paragraphs: <String>[
          'Le pronomines personal include subjecto, objecto, possessive e formas independente.',
        ],
        bullets: <String>[
          'Subjecto: io, tu, ille, illa, illo, on, nos, vos, illes',
          'Objecto: me, te, le, la, lo, se, nos, vos, les, las, los',
          'Possessive: mi, tu, su, nostre, vostre, lor',
        ],
      ),
      AppendixSection(
        title: '4. Articulos e substantivos',
        paragraphs: <String>[
          'Le articulo definite es le; le articulo indefinite es un. Le plural del substantivos se forma con -s post un vocal e -es post un consonante.',
        ],
      ),
    ],
  ),
  'numeros': AppendixContent(
    slug: 'numeros',
    title: 'Numeros',
    sections: <AppendixSection>[
      AppendixSection(
        title: 'Cardinales',
        paragraphs: <String>[
          'un, duo, tres, quatro, cinque, sex, septe, octo, novem, dece',
        ],
      ),
    ],
  ),
  'contos': AppendixContent(
    slug: 'contos',
    title: 'Contos legite',
    sections: <AppendixSection>[
      AppendixSection(
        title: 'Collection',
        paragraphs: <String>[
          'Iste pagina servira pro reunir contos e altere materiales de lectura migrate al nove frontend.',
        ],
      ),
    ],
  ),
};

const Map<String, VocabMeaning> vocabMeanings = <String, VocabMeaning>{
  'familia': VocabMeaning(
    term: 'familia',
    meanings: <String, String>{
      'es': 'familia',
      'en': 'family',
      'it': 'famiglia',
      'pt': 'família',
    },
  ),
  'patre': VocabMeaning(
    term: 'patre',
    meanings: <String, String>{
      'es': 'padre',
      'en': 'father',
      'it': 'padre',
      'pt': 'pai',
    },
  ),
  'matre': VocabMeaning(
    term: 'matre',
    meanings: <String, String>{
      'es': 'madre',
      'en': 'mother',
      'it': 'madre',
      'pt': 'mãe',
    },
  ),
  'soror': VocabMeaning(
    term: 'soror',
    meanings: <String, String>{
      'es': 'hermana',
      'en': 'sister',
      'it': 'sorella',
      'pt': 'irmã',
    },
  ),
  'casa': VocabMeaning(
    term: 'casa',
    meanings: <String, String>{
      'es': 'casa',
      'en': 'house',
      'it': 'casa',
      'pt': 'casa',
    },
  ),
  'citate': VocabMeaning(
    term: 'citate',
    meanings: <String, String>{
      'es': 'ciudad',
      'en': 'city',
      'it': 'città',
      'pt': 'cidade',
    },
  ),
  'medico': VocabMeaning(
    term: 'medico',
    meanings: <String, String>{
      'es': 'médico',
      'en': 'doctor',
      'it': 'medico',
      'pt': 'médico',
    },
  ),
  'hospital': VocabMeaning(
    term: 'hospital',
    meanings: <String, String>{
      'es': 'hospital',
      'en': 'hospital',
      'it': 'ospedale',
      'pt': 'hospital',
    },
  ),
  'homine': VocabMeaning(
    term: 'homine',
    meanings: <String, String>{
      'es': 'hombre',
      'en': 'man',
      'it': 'uomo',
      'pt': 'homem',
    },
  ),
  'schola': VocabMeaning(
    term: 'schola',
    meanings: <String, String>{
      'es': 'escuela',
      'en': 'school',
      'it': 'scuola',
      'pt': 'escola',
    },
  ),
  'infantes': VocabMeaning(
    term: 'infantes',
    meanings: <String, String>{
      'es': 'niños',
      'en': 'children',
      'it': 'bambini',
      'pt': 'crianças',
    },
  ),
  'libros': VocabMeaning(
    term: 'libros',
    meanings: <String, String>{
      'es': 'libros',
      'en': 'books',
      'it': 'libri',
      'pt': 'livros',
    },
  ),
  'historia': VocabMeaning(
    term: 'historia',
    meanings: <String, String>{
      'es': 'historia',
      'en': 'history',
      'it': 'storia',
      'pt': 'história',
    },
  ),
  'linguas': VocabMeaning(
    term: 'linguas',
    meanings: <String, String>{
      'es': 'idiomas',
      'en': 'languages',
      'it': 'lingue',
      'pt': 'línguas',
    },
  ),
  'interlingua': VocabMeaning(
    term: 'interlingua',
    meanings: <String, String>{
      'es': 'interlingua',
      'en': 'Interlingua',
      'it': 'Interlingua',
      'pt': 'Interlíngua',
    },
  ),
  'gratia': VocabMeaning(
    term: 'gratia',
    meanings: <String, String>{
      'es': 'gracia',
      'en': 'grace',
      'it': 'grazia',
      'pt': 'graça',
    },
  ),
};
