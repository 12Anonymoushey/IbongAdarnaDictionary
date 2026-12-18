enum PilakProductCategory { theme, feature, material }

class PilakProduct {
  const PilakProduct({
    required this.id,
    required this.name,
    required this.price,
    required this.description,
    required this.category,
    this.assetPath,
    this.themeId,
  });

  final String id;
  final String name;
  final int price;
  final String description;
  final PilakProductCategory category;
  final String? assetPath;
  final String? themeId;
}

const pilakProducts = <PilakProduct>[
  PilakProduct(
    id: 'theme_armenya_forest',
    name: 'Kagubatan ng Armenya',
    price: 300,
    description: 'Tema na may malalalim na kulay ng kagubatan.',
    category: PilakProductCategory.theme,
    themeId: 'armenya_forest',
  ),
  PilakProduct(
    id: 'theme_berbanya_crimson',
    name: 'Pulang Berbanya',
    price: 300,
    description: 'Maharlikang pulang tema para sa kaharian ng Berbanya.',
    category: PilakProductCategory.theme,
    themeId: 'berbanya_crimson',
  ),
  PilakProduct(
    id: 'theme_cave_ermitanyo',
    name: 'Yungib ng Ermitanyo',
    price: 500,
    description: 'Purong itim na tema para sa mga iskring OLED.',
    category: PilakProductCategory.theme,
    themeId: 'cave_ermitanyo',
  ),
  PilakProduct(
    id: 'theme_sepia_manuscript',
    name: 'Manuskritong Sepia',
    price: 800,
    description: 'Mainit at papel na kulay na parang sinaunang manuskrito.',
    category: PilakProductCategory.theme,
    themeId: 'sepia_manuscript',
  ),
  PilakProduct(
    id: 'theme_typewriter_typography',
    name: 'Tipograpiyang Makinilya',
    price: 1000,
    description: 'Pantay-puwang na titik para sa kabuuang anyo ng aplikasyon.',
    category: PilakProductCategory.theme,
    themeId: 'typewriter_typography',
  ),
  PilakProduct(
    id: 'theme_piedras_gold',
    name: 'Gintong Piedras Platas',
    price: 1500,
    description: 'Matingkad na gintong kulay para sa mahahalagang bahagi.',
    category: PilakProductCategory.theme,
    themeId: 'piedras_platas_gold',
  ),
  PilakProduct(
    id: 'theme_cristales_glass',
    name: 'Reyno de los Cristales',
    price: 2000,
    description: 'Malamig at mala-kristal na kulay ng kaharian.',
    category: PilakProductCategory.theme,
    themeId: 'cristales_glass',
  ),
  PilakProduct(
    id: 'theme_8bit_retro',
    name: 'Paraan ng Retro na 8-Bit',
    price: 4500,
    description:
        'Matitingkad na kulay na hango sa piksel at parisukat na kard.',
    category: PilakProductCategory.theme,
    themeId: '8bit_retro',
  ),
  PilakProduct(
    id: 'theme_colonial_calligraphy',
    name: 'Kolonyal na Kaligrapiya',
    price: 5000,
    description: 'Serip na titik na hango sa mga lumang aklat.',
    category: PilakProductCategory.theme,
    themeId: 'colonial_calligraphy',
  ),
  PilakProduct(
    id: 'theme_baybayin_overlay',
    name: 'Patong na Iskrip Baybayin',
    price: 7500,
    description: 'Hango sa Baybayin ang anyong biswal ng panlabas na ayos.',
    category: PilakProductCategory.theme,
    themeId: 'baybayin_overlay',
  ),
  PilakProduct(
    id: 'streak_freeze',
    name: 'Pangligtas sa Sunod-sunod na Araw',
    price: 0,
    description:
        'Pinananatili ang kasalukuyang sunod-sunod na araw sa loob ng 24 oras.',
    category: PilakProductCategory.feature,
  ),
  PilakProduct(
    id: 'quiz_decay_reset',
    name: 'Pagbawi sa Bawas-Gantimpala',
    price: 0,
    description: 'Minsanang pag-alis sa kabawasan ng gantimpala sa pagsusulit.',
    category: PilakProductCategory.feature,
  ),
  PilakProduct(
    id: 'home_screen_widget',
    name: 'Kard sa Pangunahing Iskrin',
    price: 0,
    description: 'Binubuksan ang kard ng Salita ng Araw sa aplikasyon.',
    category: PilakProductCategory.feature,
  ),
  PilakProduct(
    id: 'advanced_sql_filters',
    name: 'Masusing Pansalang SQL',
    price: 0,
    description:
        'Nagbibigay-daan sa pagsala ayon sa kabanata at bahagi ng pananalita.',
    category: PilakProductCategory.feature,
  ),
  PilakProduct(
    id: 'local_sqlite_backup',
    name: 'Lokal na Kopyang Pangkaligtasan ng SQLite',
    price: 0,
    description:
        'Nagbibigay-daan sa paggawa ng kopya ng lokal na imbakan ng datos.',
    category: PilakProductCategory.feature,
  ),
  PilakProduct(
    id: 'night_mode_scheduler',
    name: 'Tagatakda ng Paraang Gabi',
    price: 0,
    description: 'Awtomatikong nagpapadilim ng tema mula alas-sais ng gabi.',
    category: PilakProductCategory.feature,
  ),
  PilakProduct(
    id: 'custom_quiz_architect',
    name: 'Tagapagdisenyo ng Pagsusulit',
    price: 0,
    description:
        'Binubuksan ang pagsusulit na nakatuon sa mga piniling kabanata.',
    category: PilakProductCategory.feature,
  ),
  PilakProduct(
    id: 'audio_pronunciation',
    name: 'Bigkas na May Tunog',
    price: 0,
    description: 'Binubuksan ang pagbigkas ng mga salita sa pamamagitan ng makinang pambigkas.',
    category: PilakProductCategory.feature,
  ),
  PilakProduct(
    id: 'csv_bulk_exporter',
    name:
        'Maramihang Pagluwas sa Talaksan ng Halaga na Pinaghihiwalay ng Kuwit',
    price: 0,
    description: 'Nagbibigay-daan sa pagluwas ng mga itinabing salita bilang talaksan ng halagang pinaghihiwalay ng kuwit.',
    category: PilakProductCategory.feature,
  ),
  PilakProduct(
    id: 'spaced_repetition_engine',
    name: 'Makina ng Paulit-ulit na Pag-aaral',
    price: 0,
    description:
        'Nagbibigay-daan sa paraang inuuna ang pag-aaral ng mga maling sagot.',
    category: PilakProductCategory.feature,
  ),
  PilakProduct(
    id: 'blank_study_worksheets',
    name: 'Mga Blangkong Papel-Pampag-aaral',
    price: 0,
    description: 'PDF ng mga blangkong talahanayan para sa pag-aaral.',
    category: PilakProductCategory.material,
    assetPath: 'assets/marketplace/blank_study_worksheets.pdf',
  ),
  PilakProduct(
    id: 'pixel_art_wallpapers',
    name: 'Mga Larawang-Pambalot na Pixel',
    price: 0,
    description: 'ZIP na naglalaman ng sampung larawan para sa telepono.',
    category: PilakProductCategory.material,
    assetPath: 'assets/marketplace/pixel_art_wallpapers.zip',
  ),
  PilakProduct(
    id: 'a4_flashcards_basic',
    name: 'Mga Batayang Kard ng Salita A4',
    price: 0,
    description:
        'PDF na maaaring ilimbag, na naglalaman ng 50 karaniwang salita.',
    category: PilakProductCategory.material,
    assetPath: 'assets/marketplace/a4_flashcards_basic.pdf',
  ),
  PilakProduct(
    id: 'low_poly_don_juan',
    name: 'Don Juan na Hulma-Poligon',
    price: 0,
    description: 'Padron ng papel na modelo ni Don Juan.',
    category: PilakProductCategory.material,
    assetPath: 'assets/marketplace/low_poly_don_juan.pdf',
  ),
  PilakProduct(
    id: 'low_poly_adarna',
    name: 'Ibong Adarna na Hulma-Poligon',
    price: 0,
    description: 'Padron ng Ibong Adarna na may mga tupi ng pakpak.',
    category: PilakProductCategory.material,
    assetPath: 'assets/marketplace/low_poly_adarna.pdf',
  ),
  PilakProduct(
    id: 'character_alliance_map',
    name: 'Mapa ng mga Alyansa ng Tauhan',
    price: 0,
    description: 'Tsart ng mga ugnayan at pagtataksil ng mga tauhan.',
    category: PilakProductCategory.material,
    assetPath: 'assets/marketplace/character_alliance_map.pdf',
  ),
  PilakProduct(
    id: 'geographical_realm_map',
    name: 'Mapa ng mga Kaharian',
    price: 0,
    description: 'Mapa ng mga kahariang binagtas sa kuwento.',
    category: PilakProductCategory.material,
    assetPath: 'assets/marketplace/geographical_realm_map.pdf',
  ),
  PilakProduct(
    id: 'full_400_word_flashcards',
    name: 'Kumpletong 400 Kard ng Salita',
    price: 0,
    description:
        'Mga kard ng salita mula sa talahuluganan na maaaring ilimbag.',
    category: PilakProductCategory.material,
    assetPath: 'assets/marketplace/full_400_word_flashcards.pdf',
  ),
  PilakProduct(
    id: 'complete_plot_flowchart',
    name: 'Buong Daloy ng Banghay',
    price: 0,
    description: 'Daloy ng mga pangyayari sa 46 kabanata.',
    category: PilakProductCategory.material,
    assetPath: 'assets/marketplace/complete_plot_flowchart.pdf',
  ),
  PilakProduct(
    id: 'teacher_answer_keys',
    name: 'Mga Susi sa Sagot ng Guro',
    price: 0,
    description: 'Mga gabay sa sagot para sa mga gawaing pangklase.',
    category: PilakProductCategory.material,
    assetPath: 'assets/marketplace/teacher_answer_keys.pdf',
  ),
];

const pilakThemeIds = <String>{
  'armenya_forest',
  'berbanya_crimson',
  'cave_ermitanyo',
  'sepia_manuscript',
  'typewriter_typography',
  'piedras_platas_gold',
  'cristales_glass',
  '8bit_retro',
  'colonial_calligraphy',
  'baybayin_overlay',
};

PilakProduct? pilakProductById(String id) {
  for (final product in pilakProducts) {
    if (product.id == id) return product;
  }
  return null;
}
