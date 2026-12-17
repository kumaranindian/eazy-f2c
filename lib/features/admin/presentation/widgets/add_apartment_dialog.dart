import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/features/admin/models/apartment_model.dart';
import 'package:f2c/features/admin/providers/apartment_providers.dart';
import 'package:f2c/features/admin/providers/hub_providers.dart';
import 'package:f2c/features/authentication/providers/auth_providers.dart';

class AddApartmentDialog extends ConsumerStatefulWidget {
  const AddApartmentDialog({super.key});

  @override
  ConsumerState<AddApartmentDialog> createState() => _AddApartmentDialogState();
}

class _AddApartmentDialogState extends ConsumerState<AddApartmentDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _locationController = TextEditingController();
  final _deliveryTimeController = TextEditingController();
  final _pickupPointController = TextEditingController();
  String? _selectedHubId;
  String? _selectedHubName;
  String _deliveryDay = 'Saturday';
  bool _isActive = true;
  bool _isLoading = false;

  final List<String> _deliveryDays = [
    'Saturday',
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _locationController.dispose();
    _deliveryTimeController.dispose();
    _pickupPointController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedHubId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a HUB'),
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

      final apartment = ApartmentModel(
        id: '',
        name: _nameController.text.trim(),
        hubId: _selectedHubId!,
        hubName: _selectedHubName!,
        location: _locationController.text.trim(),
        deliveryDay: _deliveryDay,
        deliveryTime: _deliveryTimeController.text.trim(),
        pickupPoint: _pickupPointController.text.trim(),
        isActive: _isActive,
        isDeleted: false,
        createdAt: DateTime.now(),
        createdBy: user.id,
        totalCustomers: 0,
      );

      final repository = ref.read(apartmentRepositoryProvider);
      await repository.createApartment(apartment, user.id, user.role);

      // Refresh stats to update metrics
      ref.invalidate(apartmentStatsProvider);

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Apartment created successfully'),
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
    final hubsAsync = ref.watch(hubsStreamProvider);

    return AppDialog(
      title: 'Add New Apartment',
      subtitle: 'Register an apartment and its delivery slot',
      icon: Icons.apartment_outlined,
      maxWidth: 640,
      actions: [
        OutlinedButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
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
          label: Text(_isLoading ? 'Creating...' : 'Create Apartment'),
        ),
      ],
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AppFormSectionLabel('Apartment details'),
            AppFormGrid(
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Apartment Name *',
                    hintText: 'Enter apartment name',
                    prefixIcon: Icon(Icons.apartment_outlined),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Apartment name is required';
                    }
                    return null;
                  },
                ),
                hubsAsync.when(
                  data: (hubs) {
                    final activeHubs = hubs.where((h) => !h.isDeleted).toList();
                    return DropdownButtonFormField<String>(
                      value: _selectedHubId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'HUB *',
                        hintText: 'Select HUB',
                        prefixIcon: Icon(Icons.hub_outlined),
                      ),
                      items: activeHubs.map((hub) {
                        return DropdownMenuItem<String>(
                          value: hub.id,
                          child: Text(hub.name, overflow: TextOverflow.ellipsis),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          final hub = activeHubs.firstWhere((h) => h.id == value);
                          setState(() {
                            _selectedHubId = value;
                            _selectedHubName = hub.name;
                          });
                        }
                      },
                      validator: (value) {
                        if (value == null) {
                          return 'HUB is required';
                        }
                        return null;
                      },
                    );
                  },
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (error, stack) => Text(
                    'Error loading HUBs: $error',
                    style: const TextStyle(color: AppColors.error),
                  ),
                ),
                AppFormGridItem(
                  fullWidth: true,
                  child: TextFormField(
                    controller: _locationController,
                    decoration: const InputDecoration(
                      labelText: 'Location *',
                      hintText: 'Enter location',
                      prefixIcon: Icon(Icons.location_on_outlined),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Location is required';
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            const AppFormSectionLabel('Delivery'),
            AppFormGrid(
              children: [
                DropdownButtonFormField<String>(
                  value: _deliveryDay,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Delivery Day *',
                    prefixIcon: Icon(Icons.calendar_today_outlined),
                  ),
                  items: _deliveryDays.map((day) {
                    return DropdownMenuItem<String>(
                      value: day,
                      child: Text(day),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _deliveryDay = value);
                    }
                  },
                ),
                TextFormField(
                  controller: _deliveryTimeController,
                  decoration: const InputDecoration(
                    labelText: 'Delivery Time *',
                    hintText: 'e.g., 08:00 AM',
                    prefixIcon: Icon(Icons.access_time),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Delivery time is required';
                    }
                    return null;
                  },
                ),
                TextFormField(
                  controller: _pickupPointController,
                  decoration: const InputDecoration(
                    labelText: 'Pickup Point *',
                    hintText: 'Enter pickup point',
                    prefixIcon: Icon(Icons.place_outlined),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Pickup point is required';
                    }
                    return null;
                  },
                ),
                DropdownButtonFormField<bool>(
                  value: _isActive,
                  decoration: const InputDecoration(
                    labelText: 'Status *',
                    prefixIcon: Icon(Icons.toggle_on_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: true,
                      child: Text('Active'),
                    ),
                    DropdownMenuItem(
                      value: false,
                      child: Text('Inactive'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _isActive = value);
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
