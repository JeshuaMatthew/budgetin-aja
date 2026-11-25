class DefaultCategorySpec {
  const DefaultCategorySpec({
    required this.name,
    required this.type,
    required this.icon,
    required this.colorIndex,
  });

  final String name;
  final String type;
  final String icon;
  final int colorIndex;
}

const List<DefaultCategorySpec> kDefaultCategories = [
  DefaultCategorySpec(name: 'Makan', type: 'EXPENSE', icon: 'restaurant', colorIndex: 0),
  DefaultCategorySpec(name: 'Ngopi', type: 'EXPENSE', icon: 'local_cafe', colorIndex: 7),
  DefaultCategorySpec(name: 'Jajan', type: 'EXPENSE', icon: 'cookie', colorIndex: 4),
  DefaultCategorySpec(name: 'Bus', type: 'EXPENSE', icon: 'directions_bus', colorIndex: 1),
  DefaultCategorySpec(name: 'Bensin', type: 'EXPENSE', icon: 'local_gas_station', colorIndex: 1),
  DefaultCategorySpec(name: 'Buku', type: 'EXPENSE', icon: 'menu_book', colorIndex: 2),
  DefaultCategorySpec(name: 'Internet', type: 'EXPENSE', icon: 'wifi', colorIndex: 3),
  DefaultCategorySpec(name: 'Entertainment', type: 'EXPENSE', icon: 'movie', colorIndex: 4),
  DefaultCategorySpec(name: 'Kos', type: 'EXPENSE', icon: 'home', colorIndex: 5),
  DefaultCategorySpec(name: 'Belanja', type: 'EXPENSE', icon: 'shopping_bag', colorIndex: 8),
  DefaultCategorySpec(name: 'Other', type: 'EXPENSE', icon: 'apps', colorIndex: 6),
  DefaultCategorySpec(name: 'Uang Saku', type: 'INCOME', icon: 'payments', colorIndex: 1),
  DefaultCategorySpec(name: 'Beasiswa', type: 'INCOME', icon: 'school', colorIndex: 0),
  DefaultCategorySpec(name: 'Freelance', type: 'INCOME', icon: 'laptop', colorIndex: 2),
  DefaultCategorySpec(name: 'Part-time', type: 'INCOME', icon: 'work', colorIndex: 3),
  DefaultCategorySpec(name: 'Lainnya', type: 'INCOME', icon: 'add_circle', colorIndex: 6),
];
