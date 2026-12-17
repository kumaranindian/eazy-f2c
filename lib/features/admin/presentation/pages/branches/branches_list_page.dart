import 'package:f2c/core/widgets/app_ui.dart';
import 'package:flutter/material.dart';

class BranchesListPage extends StatelessWidget {
  const BranchesListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Branch Management'),
      ),
      body: const AppPage(
        child: AppSurface(
          child: AppEmptyState(
            icon: Icons.store_mall_directory_outlined,
            title: 'Branch Management Page',
          ),
        ),
      ),
    );
  }
}
