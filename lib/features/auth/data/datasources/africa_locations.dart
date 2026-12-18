/// Pays et villes d'Afrique francophone proposés à l'inscription — cf.
/// CONTEXT.md ("plusieurs villes d'Afrique francophone : Dakar, Abidjan,
/// Yaoundé, Kinshasa, Cotonou, Lomé…").
abstract final class AfricaLocations {
  static const Map<String, List<String>> citiesByCountry = {
    'Cameroun': ['Douala', 'Yaoundé', 'Garoua'],
    'Bénin': ['Cotonou', 'Porto-Novo', 'Parakou'],
    'RD Congo': ['Kinshasa', 'Lubumbashi', 'Goma'],
    'Burundi': ['Bujumbura', 'Gitega', 'Ngozi'],
    'Sénégal': ['Dakar', 'Thiès', 'Saint-Louis'],
    "Côte d'Ivoire": ['Abidjan', 'Yamoussoukro', 'Bouaké'],
    'Togo': ['Lomé', 'Kara', 'Sokodé'],
  };

  static const Map<String, String> flagByCountry = {
    'Cameroun': '🇨🇲',
    'Bénin': '🇧🇯',
    'RD Congo': '🇨🇩',
    'Burundi': '🇧🇮',
    'Sénégal': '🇸🇳',
    "Côte d'Ivoire": '🇨🇮',
    'Togo': '🇹🇬',
  };

  static const Map<String, String> dialCodeByCountry = {
    'Cameroun': '+237',
    'Bénin': '+229',
    'RD Congo': '+243',
    'Burundi': '+257',
    'Sénégal': '+221',
    "Côte d'Ivoire": '+225',
    'Togo': '+228',
  };

  /// Premier niveau de subdivision administrative, pour le filtrage
  /// géographique des alertes (un utilisateur ne voit que les alertes de son
  /// pays ET de sa région/province). Peu importe le nom local du niveau
  /// (région, département, province) : seule la valeur compte pour filtrer.
  ///
  /// Couvre pour l'instant uniquement les 4 pays validés (Cameroun, Bénin,
  /// RD Congo, Burundi — Burundi vérifié post-réforme 2023 : 18 → 5
  /// provinces). Les 3 autres pays de [citiesByCountry] n'ont pas encore de
  /// liste de régions vérifiée ; [regionOptionsFor] retombe alors sur la
  /// liste des villes en attendant.
  static const Map<String, List<String>> regionsByCountry = {
    'Cameroun': [
      'Adamaoua',
      'Centre',
      'Est',
      'Extrême-Nord',
      'Littoral',
      'Nord',
      'Nord-Ouest',
      'Ouest',
      'Sud',
      'Sud-Ouest',
    ],
    'Bénin': [
      'Alibori',
      'Atacora',
      'Atlantique',
      'Borgou',
      'Collines',
      'Couffo',
      'Donga',
      'Littoral',
      'Mono',
      'Ouémé',
      'Plateau',
      'Zou',
    ],
    'RD Congo': [
      'Bas-Uele',
      'Équateur',
      'Haut-Katanga',
      'Haut-Lomami',
      'Haut-Uele',
      'Ituri',
      'Kasaï',
      'Kasaï-Central',
      'Kasaï-Oriental',
      'Kinshasa',
      'Kongo-Central',
      'Kwango',
      'Kwilu',
      'Lomami',
      'Lualaba',
      'Mai-Ndombe',
      'Maniema',
      'Mongala',
      'Nord-Kivu',
      'Nord-Ubangi',
      'Sankuru',
      'Sud-Kivu',
      'Sud-Ubangi',
      'Tanganyika',
      'Tshopo',
      'Tshuapa',
    ],
    'Burundi': ['Buhumuza', 'Bujumbura', 'Burunga', 'Butanyerera', 'Gitega'],
  };

  /// Nom local du niveau de subdivision ("Région", "Province", ...), pour
  /// l'étiquette affichée à l'écran.
  static const Map<String, String> regionLabelByCountry = {
    'Cameroun': 'Région',
    'Bénin': 'Département',
    'RD Congo': 'Province',
    'Burundi': 'Province',
  };

  /// Options à proposer pour le sélecteur de région d'un [country] donné :
  /// la vraie liste si elle est vérifiée, sinon la liste des villes en repli.
  static List<String> regionOptionsFor(String country) =>
      regionsByCountry[country] ?? citiesByCountry[country] ?? const [];

  /// Région (ou province, département) où se trouve chaque ville proposée.
  /// Sert à pré-remplir la région quand l'utilisateur choisit sa ville : sans
  /// cela, la première région de la liste (ex. Adamaoua) restait sélectionnée
  /// pour Douala et aucun hôpital ni pharmacie n'était trouvé.
  static const Map<String, Map<String, String>> regionByCity = {
    'Cameroun': {'Douala': 'Littoral', 'Yaoundé': 'Centre', 'Garoua': 'Nord'},
    'Bénin': {
      'Cotonou': 'Littoral',
      'Porto-Novo': 'Ouémé',
      'Parakou': 'Borgou',
    },
    'RD Congo': {
      'Kinshasa': 'Kinshasa',
      'Lubumbashi': 'Haut-Katanga',
      'Goma': 'Nord-Kivu',
    },
    'Burundi': {
      'Bujumbura': 'Bujumbura',
      'Gitega': 'Gitega',
      'Ngozi': 'Butanyerera',
    },
  };

  /// Région à sélectionner par défaut pour une ville : celle de la ville si
  /// elle est connue, sinon la ville elle-même quand elle sert de région
  /// (pays sans liste vérifiée), sinon la première option.
  static String defaultRegionFor(String country, String city) {
    final options = regionOptionsFor(country);
    final known = regionByCity[country]?[city];
    if (known != null && options.contains(known)) return known;
    if (options.contains(city)) return city;
    return options.first;
  }

  /// Étiquette à afficher pour le sélecteur de région d'un [country] donné.
  static String regionLabelFor(String country) =>
      regionLabelByCountry[country] ?? 'Ville';

  /// Coordonnées approximatives (centre-ville) de chaque ville proposée :
  /// servent à proposer d'office la ville la plus proche à un visiteur.
  static const Map<String, Map<String, (double, double)>> coordinatesByCity = {
    'Cameroun': {
      'Douala': (4.0511, 9.7679),
      'Yaoundé': (3.8480, 11.5021),
      'Garoua': (9.3017, 13.3921),
    },
    'Bénin': {
      'Cotonou': (6.3703, 2.3912),
      'Porto-Novo': (6.4969, 2.6289),
      'Parakou': (9.3372, 2.6303),
    },
    'RD Congo': {
      'Kinshasa': (-4.4419, 15.2663),
      'Lubumbashi': (-11.6876, 27.5026),
      'Goma': (-1.6585, 29.2203),
    },
    'Burundi': {
      'Bujumbura': (-3.3614, 29.3599),
      'Gitega': (-3.4271, 29.9246),
      'Ngozi': (-2.9075, 29.8306),
    },
    'Sénégal': {
      'Dakar': (14.7167, -17.4677),
      'Thiès': (14.7910, -16.9359),
      'Saint-Louis': (16.0326, -16.4818),
    },
    "Côte d'Ivoire": {
      'Abidjan': (5.3600, -4.0083),
      'Yamoussoukro': (6.8276, -5.2893),
      'Bouaké': (7.6906, -5.0300),
    },
    'Togo': {
      'Lomé': (6.1375, 1.2123),
      'Kara': (9.5511, 1.1861),
      'Sokodé': (8.9833, 1.1333),
    },
  };
}
