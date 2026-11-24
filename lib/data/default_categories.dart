import 'app_database.dart';

class DefaultCategorySpec {
  const DefaultCategorySpec({
    required this.name,
    required this.type,
    required this.icon,
    required this.colorIndex,
  });

  final String name;
  final CategoryType type;
  final String icon;
  final int colorIndex;
}

const List<DefaultCategorySpec> kDefaultCategories = <DefaultCategorySpec>[
  DefaultCategorySpec(
    name: 'Makan',
    type: CategoryType.expense,
    icon: 'restaurant',
    colorIndex: 0,
  ),
  DefaultCategorySpec(
    name: 'Ngopi',
    type: CategoryType.expense,
    icon: 'local_cafe',
    colorIndex: 7,
  ),
  DefaultCategorySpec(
    name: 'Jajan',
    type: CategoryType.expense,
    icon: 'cookie',
    colorIndex: 4,
  ),
  DefaultCategorySpec(
    name: 'Bus',
    type: CategoryType.expense,
    icon: 'directions_bus',
    colorIndex: 1,
  ),
  DefaultCategorySpec(
    name: 'Bensin',
    type: CategoryType.expense,
    icon: 'local_gas_station',
    colorIndex: 1,
  ),
  DefaultCategorySpec(
    name: 'Buku',
    type: CategoryType.expense,
    icon: 'menu_book',
    colorIndex: 2,
  ),
  DefaultCategorySpec(
    name: 'Internet',
    type: CategoryType.expense,
    icon: 'wifi',
    colorIndex: 3,
  ),
  DefaultCategorySpec(
    name: 'Entertainment',
    type: CategoryType.expense,
    icon: 'movie',
    colorIndex: 4,
  ),
  DefaultCategorySpec(
    name: 'Kos',
    type: CategoryType.expense,
    icon: 'home',
    colorIndex: 5,
  ),
  DefaultCategorySpec(
    name: 'Belanja',
    type: CategoryType.expense,
    icon: 'shopping_bag',
    colorIndex: 8,
  ),
  DefaultCategorySpec(
    name: 'Other',
    type: CategoryType.expense,
    icon: 'apps',
    colorIndex: 6,
  ),
  DefaultCategorySpec(
    name: 'Uang Saku',
    type: CategoryType.income,
    icon: 'payments',
    colorIndex: 1,
  ),
  DefaultCategorySpec(
    name: 'Beasiswa',
    type: CategoryType.income,
    icon: 'school',
    colorIndex: 0,
  ),
  DefaultCategorySpec(
    name: 'Freelance',
    type: CategoryType.income,
    icon: 'laptop',
    colorIndex: 2,
  ),
  DefaultCategorySpec(
    name: 'Part-time',
    type: CategoryType.income,
    icon: 'work',
    colorIndex: 3,
  ),
  DefaultCategorySpec(
    name: 'Lainnya',
    type: CategoryType.income,
    icon: 'add_circle',
    colorIndex: 6,
  ),
];
