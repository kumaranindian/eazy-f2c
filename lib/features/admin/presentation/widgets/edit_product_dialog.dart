import 'package:flutter/material.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:f2c/features/admin/models/product_model.dart';
import 'package:f2c/features/admin/models/category_model.dart';
import 'package:f2c/features/admin/models/unit_model.dart';
import 'package:f2c/features/admin/providers/product_providers.dart';
import 'package:f2c/features/admin/providers/category_providers.dart';
import 'package:f2c/features/admin/providers/farmer_providers.dart';
import 'package:f2c/features/admin/providers/unit_providers.dart';
import 'package:f2c/features/admin/presentation/widgets/firebase_image_picker.dart';
import 'package:f2c/features/authentication/providers/auth_providers.dart';

class EditProductDialog extends ConsumerStatefulWidget {
  final ProductModel product;

  const EditProductDialog({
    super.key,
    required this.product,
  });

  @override
  ConsumerState<EditProductDialog> createState() => _EditProductDialogState();
}

class _EditProductDialogState extends ConsumerState<EditProductDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _displayNameController;
  late TextEditingController _descriptionController;
  late TextEditingController _priceController;
  late TextEditingController _profitMarginController;
  late TextEditingController _newUnitController;
  late TextEditingController _newCategoryController;
  late TextEditingController _stockController;
  String? _selectedCategoryId;
  String? _selectedFarmerId;
  String? _selectedUnitId;
  String? _imageUrl;
  late bool _isActive;
  bool _isLoading = false;
  bool _isCreatingNewCategory = false;
  bool _isCreatingNewUnit = false;
  int _currentStep = 0;
  final int _totalSteps = 5;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.product.name);
    _displayNameController = TextEditingController(text: widget.product.displayName);
    _descriptionController = TextEditingController(text: widget.product.description);
    _priceController = TextEditingController(text: widget.product.price.toString());
    _profitMarginController = TextEditingController(text: widget.product.profitMargin.toString());
    _newUnitController = TextEditingController();
    _newCategoryController = TextEditingController();
    _stockController = TextEditingController(text: widget.product.stockQuantity.toString());
    _selectedFarmerId = widget.product.farmerId;
    _imageUrl = widget.product.imageUrl;
    _isActive = widget.product.isActive;
    
    // Initialize category and unit IDs after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeCategoryAndUnitIds();
    });
  }
  
  void _initializeCategoryAndUnitIds() {
    final categories = ref.read(categoriesStreamProvider).value ?? [];
    final units = ref.read(unitsStreamProvider).value ?? [];
    final product = widget.product;

    if (categories.isEmpty && units.isEmpty) return;

    // Find category ID matching product's category name
    if (_selectedCategoryId == null && categories.isNotEmpty) {
      final matchingCategory = categories.firstWhere(
        (cat) => cat.name == product.category,
        orElse: () => categories.first,
      );
      _selectedCategoryId = matchingCategory.id;
    }

    // Find unit ID matching product's unit symbol or name
    if (_selectedUnitId == null && units.isNotEmpty) {
      final matchingUnit = units.firstWhere(
        (unit) =>
            unit.symbol == product.unit ||
            unit.name.toLowerCase() == product.unit.toLowerCase(),
        orElse: () => units.first,
      );
      _selectedUnitId = matchingUnit.id;
    }

    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _displayNameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _profitMarginController.dispose();
    _newUnitController.dispose();
    _newCategoryController.dispose();
    _stockController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_imageUrl == null || _imageUrl!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please upload a product image'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!_isCreatingNewCategory && (_selectedCategoryId == null || _selectedCategoryId!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a category'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_isCreatingNewCategory && _newCategoryController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a category name'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!_isCreatingNewUnit && (_selectedUnitId == null || _selectedUnitId!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a unit'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_isCreatingNewUnit && _newUnitController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a unit name'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_selectedFarmerId == null || _selectedFarmerId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a farmer'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = ref.read(currentUserProvider).value;
      if (user == null) {
        throw Exception('User not found');
      }

      String categoryName = '';
      
      // Create new category if needed
      if (_isCreatingNewCategory) {
        final category = CategoryModel(
          id: '',
          name: _newCategoryController.text.trim(),
          description: '',
          isActive: true,
          isDeleted: false,
          createdAt: DateTime.now(),
          createdBy: user.id,
        );
        
        final categoryRepository = ref.read(categoryRepositoryProvider);
        final categoryId = await categoryRepository.createCategory(
          category,
          user.id,
          user.role,
        );
        categoryName = _newCategoryController.text.trim();
        _selectedCategoryId = categoryId;
      } else {
        // Get category name from selected category
        final categories = ref.read(categoriesStreamProvider).value ?? [];
        final selectedCategory = categories.firstWhere(
          (cat) => cat.id == _selectedCategoryId,
          orElse: () => throw Exception('Category not found'),
        );
        categoryName = selectedCategory.name;
      }

      String unitSymbol = '';
      
      // Create new unit if needed
      if (_isCreatingNewUnit) {
        final unit = UnitModel(
          id: '',
          name: _newUnitController.text.trim(),
          symbol: _newUnitController.text.trim().toLowerCase(),
          category: categoryName == 'Meat' ? 'meat' : 'grocery',
          isActive: true,
          isDeleted: false,
          createdAt: DateTime.now(),
          createdBy: user.id,
        );
        
        final unitRepository = ref.read(unitRepositoryProvider);
        final createdUnit = await unitRepository.createUnit(unit);
        unitSymbol = createdUnit.symbol;
        _selectedUnitId = createdUnit.id;
      } else {
        // Get unit symbol from selected unit
        final units = ref.read(unitsStreamProvider).value ?? [];
        final selectedUnit = units.firstWhere(
          (unit) => unit.id == _selectedUnitId,
          orElse: () => throw Exception('Unit not found'),
        );
        unitSymbol = selectedUnit.symbol;
      }

      final updatedProduct = widget.product.copyWith(
        name: _nameController.text.trim(),
        displayName: _displayNameController.text.trim(),
        description: _descriptionController.text.trim(),
        imageUrl: _imageUrl!,
        price: double.parse(_priceController.text.trim()),
        profitMargin: double.tryParse(_profitMarginController.text.trim()) ?? 0.0,
        unit: unitSymbol,
        category: categoryName,
        farmerId: _selectedFarmerId,
        isActive: _isActive,
        updatedAt: DateTime.now(),
        updatedBy: user.id,
        stockQuantity: int.tryParse(_stockController.text.trim()) ?? 0,
      );

      final repository = ref.read(productRepositoryProvider);
      await repository.updateProduct(
        widget.product.id,
        updatedProduct,
        user.id,
        user.role,
      );

      // Refresh stats to update metrics
      ref.invalidate(productStatsProvider);

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Product updated successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }


  @override
  Widget build(BuildContext context) {
    // Re-initialize unit and category IDs whenever the underlying streams update
    ref.listen(categoriesStreamProvider, (_, __) => _initializeCategoryAndUnitIds());
    ref.listen(unitsStreamProvider, (_, __) => _initializeCategoryAndUnitIds());

    return AppDialog(
      title: 'Edit Product',
      subtitle: 'Step ${_currentStep + 1} of $_totalSteps · ${_stepTitles[_currentStep]}',
      icon: Icons.edit_outlined,
      maxWidth: 960,
      actions: _buildNavigationButtons(),
      child: Form(
        key: _formKey,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 760;
            final stepBody = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Step indicator
                _buildStepIndicator(),
                const SizedBox(height: AppSpacing.xl),

                // Step content
                ConstrainedBox(
                  constraints: BoxConstraints(minHeight: isWide ? 360 : 0),
                  child: _buildStepContent(),
                ),
              ],
            );

            if (!isWide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  stepBody,
                  const SizedBox(height: AppSpacing.xl),
                  _buildSummaryPanel(),
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Left side - Form steps
                Expanded(child: stepBody),
                const SizedBox(width: AppSpacing.xl),

                // Right side - Summary panel
                SizedBox(width: 280, child: _buildSummaryPanel()),
              ],
            );
          },
        ),
      ),
    );
  }

  static const List<String> _stepTitles = [
    'Basic information',
    'Product image',
    'Pricing & stock',
    'Category & unit',
    'Farmer & status',
  ];

  Widget _buildStepIndicator() {
    return Row(
      children: List.generate(_totalSteps, (index) {
        final isCompleted = index < _currentStep;
        final isCurrent = index == _currentStep;

        final circle = Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isCompleted || isCurrent
                ? AppColors.primary
                : AppColors.surface,
            border: Border.all(
              color: isCompleted || isCurrent
                  ? AppColors.primary
                  : AppColors.borderStrong,
            ),
          ),
          child: Center(
            child: isCompleted
                ? const Icon(Icons.check, color: Colors.white, size: 18)
                : Text(
                    '${index + 1}',
                    style: TextStyle(
                      color: isCurrent ? Colors.white : AppColors.textTertiary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
          ),
        );

        if (index == _totalSteps - 1) return circle;

        return Expanded(
          child: Row(
            children: [
              circle,
              Expanded(
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                  color: isCompleted ? AppColors.primary : AppColors.border,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildStepHeader(String title, String subtitle) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xxs),
          Text(subtitle, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _buildStepContent() {
    switch (_currentStep) {
      case 0:
        return _buildStep1BasicInfo();
      case 1:
        return _buildStep2ImageSelection();
      case 2:
        return _buildStep3Pricing();
      case 3:
        return _buildStep4CategoryUnit();
      case 4:
        return _buildStep5FarmerStatus();
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildStep1BasicInfo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStepHeader(
          'Basic Information',
          'Names shown to farmers and customers, and a short description',
        ),
        AppFormGrid(
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Product Name (Farmer) *',
                hintText: 'Enter product name for farmers',
                prefixIcon: Icon(Icons.inventory_2_outlined),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Product name is required';
                }
                return null;
              },
            ),
            Consumer(
              builder: (context, ref, child) {
                final displayNamesAsync = ref.watch(displayNamesProvider);

                return Autocomplete<String>(
                  initialValue: TextEditingValue(text: _displayNameController.text),
                  optionsBuilder: (TextEditingValue textEditingValue) async {
                    if (textEditingValue.text.length < 4) {
                      return const Iterable<String>.empty();
                    }

                    final displayNames = displayNamesAsync.value ?? [];
                    return displayNames.where((String option) {
                      return option.toLowerCase().contains(textEditingValue.text.toLowerCase());
                    });
                  },
                  fieldViewBuilder: (context, textEditingController, focusNode, onFieldSubmitted) {
                    _displayNameController.text = textEditingController.text;
                    textEditingController.addListener(() {
                      _displayNameController.text = textEditingController.text;
                    });

                    return TextFormField(
                      controller: textEditingController,
                      focusNode: focusNode,
                      decoration: const InputDecoration(
                        labelText: 'Display Name (Customer) *',
                        hintText: 'Enter display name for customers',
                        prefixIcon: Icon(Icons.storefront_outlined),
                        helperText: 'Type 4+ characters for suggestions',
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Display name is required';
                        }
                        return null;
                      },
                    );
                  },
                  onSelected: (String selection) {
                    _displayNameController.text = selection;
                  },
                );
              },
            ),
            AppFormGridItem(
              fullWidth: true,
              child: TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Description *',
                  hintText: 'Enter product description',
                  prefixIcon: Icon(Icons.description_outlined),
                  alignLabelWithHint: true,
                ),
                maxLines: 3,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Description is required';
                  }
                  return null;
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStep2ImageSelection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStepHeader(
          'Product Image',
          'Upload a high-quality image of your product',
        ),

        // Firebase Image Picker
        Center(
          child: FirebaseImagePicker(
            initialImageUrl: _imageUrl,
            onImageSelected: (url) {
              setState(() {
                _imageUrl = url;
              });
            },
            folder: 'product_images',
            width: 400,
            height: 400,
          ),
        ),

        const SizedBox(height: AppSpacing.lg),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.infoSoft,
            borderRadius: AppRadius.mdAll,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline, color: AppColors.info, size: 18),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Supported formats: JPG, PNG, GIF, WebP. Maximum size: 5MB',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep3Pricing() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStepHeader(
          'Pricing & Stock',
          'Customer price, your margin per unit and available stock',
        ),
        AppFormGrid(
          children: [
            TextFormField(
              controller: _priceController,
              decoration: const InputDecoration(
                labelText: 'Price *',
                hintText: '0.00',
                prefixIcon: Icon(Icons.currency_rupee),
                helperText: 'Includes profit margin',
              ),
              keyboardType: TextInputType.number,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Price is required';
                }
                if (double.tryParse(value.trim()) == null) {
                  return 'Invalid price';
                }
                return null;
              },
            ),
            TextFormField(
              controller: _profitMarginController,
              decoration: const InputDecoration(
                labelText: 'Profit Margin',
                hintText: '0.00',
                prefixIcon: Icon(Icons.trending_up),
                helperText: 'Profit amount per unit',
              ),
              keyboardType: TextInputType.number,
            ),
            TextFormField(
              controller: _stockController,
              decoration: const InputDecoration(
                labelText: 'Stock Quantity',
                hintText: '0',
                prefixIcon: Icon(Icons.inventory_outlined),
              ),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAddNewToggle({
    required bool value,
    required ValueChanged<bool?> onChanged,
    required String label,
  }) {
    return Row(
      children: [
        Checkbox(
          value: value,
          onChanged: onChanged,
        ),
        Flexible(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }

  Widget _buildStep4CategoryUnit() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStepHeader(
          'Category & Unit',
          'Pick an existing category and unit, or add a new one',
        ),
        AppFormGrid(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Consumer(
                  builder: (context, ref, child) {
                    final categoriesAsync = ref.watch(categoriesStreamProvider);

                    return categoriesAsync.when(
                      data: (categories) {
                        final activeCategories = categories
                            .where((cat) => !cat.isDeleted && cat.isActive)
                            .toList();

                        return DropdownButtonFormField<String>(
                          value: _selectedCategoryId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Category *',
                            hintText: 'Select category',
                            prefixIcon: Icon(Icons.category_outlined),
                          ),
                          items: activeCategories.isEmpty
                              ? [
                                  const DropdownMenuItem(
                                    value: '',
                                    child: Text('No categories available'),
                                  ),
                                ]
                              : activeCategories
                                  .map(
                                    (cat) => DropdownMenuItem(
                                      value: cat.id,
                                      child: Text(
                                        cat.name,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                          onChanged: _isCreatingNewCategory
                              ? null
                              : (value) {
                                  setState(() {
                                    _selectedCategoryId = value;
                                  });
                                },
                          validator: (value) {
                            if (!_isCreatingNewCategory &&
                                (value == null || value.isEmpty)) {
                              return 'Category is required';
                            }
                            return null;
                          },
                        );
                      },
                      loading: () => const Center(child: CircularProgressIndicator()),
                      error: (error, stack) =>
                          DropdownButtonFormField<String>(
                            decoration: const InputDecoration(
                              labelText: 'Category *',
                              prefixIcon: Icon(Icons.category_outlined),
                            ),
                            items: const [],
                            onChanged: null,
                          ),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                _buildAddNewToggle(
                  value: _isCreatingNewCategory,
                  label: 'Add new category',
                  onChanged: (value) {
                    setState(() {
                      _isCreatingNewCategory = value ?? false;
                      if (_isCreatingNewCategory) {
                        _selectedCategoryId = null;
                      }
                    });
                  },
                ),
                if (_isCreatingNewCategory) ...[
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: _newCategoryController,
                    decoration: const InputDecoration(
                      labelText: 'New Category Name *',
                      hintText: 'Enter category name',
                    ),
                    validator: (value) {
                      if (_isCreatingNewCategory && (value == null || value.trim().isEmpty)) {
                        return 'Category name is required';
                      }
                      return null;
                    },
                  ),
                ],
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Consumer(
                  builder: (context, ref, child) {
                    final unitsAsync = ref.watch(unitsStreamProvider);

                    return unitsAsync.when(
                      data: (units) {
                        final activeUnits = units
                            .where((unit) => !unit.isDeleted && unit.isActive)
                            .toList();

                        return DropdownButtonFormField<String>(
                          value: _selectedUnitId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Unit *',
                            hintText: 'Select unit',
                            prefixIcon: Icon(Icons.straighten),
                          ),
                          items: activeUnits.isEmpty
                              ? [
                                  const DropdownMenuItem(
                                    value: '',
                                    child: Text('No units available'),
                                  ),
                                ]
                              : activeUnits
                                  .map(
                                    (unit) => DropdownMenuItem(
                                      value: unit.id,
                                      child: Text(
                                        '${unit.name} (${unit.symbol})',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                          onChanged: _isCreatingNewUnit
                              ? null
                              : (value) {
                                  setState(() {
                                    _selectedUnitId = value;
                                  });
                                },
                          validator: (value) {
                            if (!_isCreatingNewUnit &&
                                (value == null || value.isEmpty)) {
                              return 'Unit is required';
                            }
                            return null;
                          },
                        );
                      },
                      loading: () => const Center(child: CircularProgressIndicator()),
                      error: (error, stack) =>
                          DropdownButtonFormField<String>(
                            decoration: const InputDecoration(
                              labelText: 'Unit *',
                              prefixIcon: Icon(Icons.straighten),
                            ),
                            items: const [],
                            onChanged: null,
                          ),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                _buildAddNewToggle(
                  value: _isCreatingNewUnit,
                  label: 'Add new unit',
                  onChanged: (value) {
                    setState(() {
                      _isCreatingNewUnit = value ?? false;
                      if (_isCreatingNewUnit) {
                        _selectedUnitId = null;
                      }
                    });
                  },
                ),
                if (_isCreatingNewUnit) ...[
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: _newUnitController,
                    decoration: const InputDecoration(
                      labelText: 'New Unit Name *',
                      hintText: 'Enter unit name',
                    ),
                    validator: (value) {
                      if (_isCreatingNewUnit && (value == null || value.trim().isEmpty)) {
                        return 'Unit name is required';
                      }
                      return null;
                    },
                  ),
                ],
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStep5FarmerStatus() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStepHeader(
          'Farmer & Status',
          'Who supplies this product and whether customers can see it',
        ),
        Consumer(
          builder: (context, ref, child) {
            final farmersAsync = ref.watch(farmersStreamProvider);

            return farmersAsync.when(
              data: (farmers) {
                final activeFarmers = farmers
                    .where((farmer) => !farmer.isDeleted && farmer.isActive)
                    .toList();

                return DropdownButtonFormField<String>(
                  value: _selectedFarmerId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Farmer',
                    hintText: 'Select farmer (optional)',
                    prefixIcon: Icon(Icons.agriculture_outlined),
                  ),
                  items: activeFarmers.isEmpty
                      ? [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('No farmers available'),
                          ),
                        ]
                      : activeFarmers
                          .map(
                            (farmer) => DropdownMenuItem(
                              value: farmer.id,
                              child: Text(
                                farmer.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedFarmerId = value;
                    });
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) =>
                  DropdownButtonFormField<String>(
                    decoration: const InputDecoration(
                      labelText: 'Farmer',
                      prefixIcon: Icon(Icons.agriculture_outlined),
                    ),
                    items: const [],
                    onChanged: null,
                  ),
            );
          },
        ),
        const SizedBox(height: AppSpacing.lg),
        Container(
          decoration: BoxDecoration(
            borderRadius: AppRadius.mdAll,
            border: Border.all(color: AppColors.border),
          ),
          child: SwitchListTile(
            title: const Text('Active Status'),
            subtitle: const Text('Enable this product for customers'),
            value: _isActive,
            onChanged: (value) {
              setState(() {
                _isActive = value;
              });
            },
          ),
        ),
      ],
    );
  }

  List<Widget> _buildNavigationButtons() {
    return [
      if (_currentStep > 0)
        OutlinedButton.icon(
          onPressed: () {
            setState(() {
              _currentStep--;
            });
          },
          icon: const Icon(Icons.arrow_back, size: 18),
          label: const Text('Back'),
        )
      else
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      if (_currentStep < _totalSteps - 1)
        ElevatedButton.icon(
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              setState(() {
                _currentStep++;
              });
            }
          },
          icon: const Icon(Icons.arrow_forward, size: 18),
          label: const Text('Next'),
        )
      else
        ElevatedButton.icon(
          onPressed: _isLoading ? null : _handleSubmit,
          icon: _isLoading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : const Icon(Icons.check, size: 18),
          label: Text(_isLoading ? 'Updating...' : 'Update Product'),
        ),
    ];
  }

  Widget _buildSummaryPanel() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Product Summary',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.md),
          _buildSummaryItem('Product Name', _nameController.text),
          _buildSummaryItem('Display Name', _displayNameController.text),
          _buildSummaryItem('Description', _descriptionController.text, maxLines: 2),
          _buildSummaryItem('Price', _priceController.text),
          _buildSummaryItem('Profit Margin', _profitMarginController.text),
          _buildSummaryItem('Stock', _stockController.text),
          if (_imageUrl != null)
            _buildSummaryItem('Image', 'Uploaded', maxLines: 2),
          _buildSummaryItem('Category', _isCreatingNewCategory ? _newCategoryController.text : _selectedCategoryId ?? 'Not selected'),
          _buildSummaryItem('Unit', _isCreatingNewUnit ? _newUnitController.text : _selectedUnitId ?? 'Not selected'),
          _buildSummaryItem('Farmer', _selectedFarmerId ?? 'Not selected'),
          _buildSummaryItem('Status', _isActive ? 'Active' : 'Inactive'),
        ],
      ),
    );
  }

  Widget _buildSummaryItem(String label, String value, {int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            value.isEmpty ? 'Not filled' : value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w500,
                ),
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
