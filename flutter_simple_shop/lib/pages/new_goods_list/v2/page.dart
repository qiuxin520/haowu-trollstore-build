import 'package:flutter/material.dart';

import '../../../modals/dataoke/category.dart';
import '../../index.dart';

class CategoryListPage extends StatelessWidget {
  final Category category;
  final Subcategory? subcategory;

  const CategoryListPage({super.key, required this.category, this.subcategory});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(subcategory?.subcname ?? category.cname),
      ),
      body: CategoryGoodsList(category, subcategory: subcategory),
    );
  }
}
