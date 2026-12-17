import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/features/admin/models/customer_model.dart';
import 'package:f2c/features/admin/providers/customer_providers.dart';
import 'package:f2c/features/admin/providers/apartment_providers.dart';
import 'package:f2c/features/authentication/providers/auth_providers.dart';

class AddCustomerDialog extends ConsumerStatefulWidget {
  const AddCustomerDialog({super.key});

  @override
  ConsumerState<AddCustomerDialog> createState() => _AddCustomerDialogState();
}

class _AddCustomerDialogState extends ConsumerState<AddCustomerDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _alternativePhoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _selectedApartmentId;
  String? _selectedApartmentName;
  String? _selectedHubId;
  String? _selectedHubName;
  String? _selectedBranchId;
  String? _selectedBranchName;
  bool _isActive = true;
  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    // Listen to email changes to auto-populate username
    _emailController.addListener(_onEmailChanged);
    // Listen to phone changes to update default password
    _phoneController.addListener(_onPhoneChanged);
  }

  void _onEmailChanged() {
    final email = _emailController.text.trim();
    if (email.isNotEmpty) {
      // Auto-populate username with email
      _usernameController.text = email;
      _generateDefaultPassword();
    }
  }

  void _onPhoneChanged() {
    _generateDefaultPassword();
  }

  void _generateDefaultPassword() {
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    
    if (email.isNotEmpty && phone.isNotEmpty) {
      // Get first 4 characters from email (before @)
      final emailPart = email.split('@')[0];
      final first4Chars = emailPart.length >= 4 
          ? emailPart.substring(0, 4) 
          : emailPart.padRight(4, '0');
      
      // Capitalize first letter
      final capitalizedPart = first4Chars[0].toUpperCase() + first4Chars.substring(1).toLowerCase();
      
      // Get last 5 digits of phone
      final phoneDigits = phone.replaceAll(RegExp(r'\D'), ''); // Remove non-digits
      final last5Digits = phoneDigits.length >= 5 
          ? phoneDigits.substring(phoneDigits.length - 5) 
          : phoneDigits.padLeft(5, '0');
      
      // Format: First4Char@Last5Digits
      final defaultPassword = '$capitalizedPart@$last5Digits';
      _passwordController.text = defaultPassword;
    }
  }

  @override
  void dispose() {
    _emailController.removeListener(_onEmailChanged);
    _phoneController.removeListener(_onPhoneChanged);
    _nameController.dispose();
    _phoneController.dispose();
    _alternativePhoneController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedApartmentId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an apartment'),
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

      final customer = CustomerModel(
        id: '',
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
        alternativePhone: _alternativePhoneController.text.trim().isEmpty
            ? null
            : _alternativePhoneController.text.trim(),
        email: _emailController.text.trim(),
        apartmentId: _selectedApartmentId!,
        apartmentName: _selectedApartmentName!,
        hubId: _selectedHubId!,
        hubName: _selectedHubName!,
        branchId: _selectedBranchId!,
        branchName: _selectedBranchName!,
        address: _addressController.text.trim(),
        isActive: _isActive,
        isDeleted: false,
        createdAt: DateTime.now(),
        createdBy: user.id,
        totalOrders: 0,
      );

      final repository = ref.read(customerRepositoryProvider);
      await repository.createCustomerWithUser(
        customer,
        _usernameController.text.trim(),
        _passwordController.text.trim(),
        user.id,
        user.role,
      );

      // Refresh stats to update metrics
      ref.invalidate(customerStatsProvider);

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Customer and user account created successfully'),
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
    final apartmentsAsync = ref.watch(apartmentsStreamProvider);

    return AppDialog(
      title: 'Add New Customer',
      subtitle: 'Create a customer account and login',
      icon: Icons.person_add_alt_outlined,
      maxWidth: 680,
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
          label: Text(_isLoading ? 'Creating...' : 'Create Customer'),
        ),
      ],
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AppFormSectionLabel('Customer details'),
            AppFormGrid(
              children: [
                AppFormGridItem(
                  fullWidth: true,
                  child: TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Customer Name *',
                      hintText: 'Enter customer name',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Customer name is required';
                      }
                      return null;
                    },
                  ),
                ),
                TextFormField(
                  controller: _phoneController,
                  decoration: const InputDecoration(
                    labelText: 'Phone *',
                    hintText: '+91 98765 43210',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                  keyboardType: TextInputType.phone,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Phone is required';
                    }
                    return null;
                  },
                ),
                TextFormField(
                  controller: _alternativePhoneController,
                  decoration: const InputDecoration(
                    labelText: 'Alternative Phone (Optional)',
                    hintText: '+91 98765 43211',
                    prefixIcon: Icon(Icons.phone_android_outlined),
                  ),
                  keyboardType: TextInputType.phone,
                ),
                AppFormGridItem(
                  fullWidth: true,
                  child: TextFormField(
                    controller: _emailController,
                    decoration: const InputDecoration(
                      labelText: 'Email *',
                      hintText: 'customer@example.com',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                    keyboardType: TextInputType.emailAddress,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Email is required';
                      }
                      if (!value.contains('@')) {
                        return 'Invalid email';
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            const AppFormSectionLabel('Login credentials'),
            AppFormGrid(
              children: [
                TextFormField(
                  controller: _usernameController,
                  decoration: const InputDecoration(
                    labelText: 'Username (for login) *',
                    hintText: 'Auto-populated from email',
                    prefixIcon: Icon(Icons.alternate_email),
                    helperText: 'Username is same as email',
                  ),
                  readOnly: true,
                  enabled: false,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Username is required';
                    }
                    if (value.trim().length < 3) {
                      return 'Username must be at least 3 characters';
                    }
                    return null;
                  },
                ),
                TextFormField(
                  controller: _passwordController,
                  decoration: InputDecoration(
                    labelText: 'Password (for login) *',
                    hintText: 'Auto-generated or edit manually',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 20,
                      ),
                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                    ),
                    helperText: 'Format: First4Char@Last5Digits (editable)',
                    helperMaxLines: 2,
                  ),
                  obscureText: _obscurePassword,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Password is required';
                    }
                    if (value.trim().length < 6) {
                      return 'Password must be at least 6 characters';
                    }
                    return null;
                  },
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            const AppFormSectionLabel('Address'),
            AppFormGrid(
              children: [
                AppFormGridItem(
                  fullWidth: true,
                  child: apartmentsAsync.when(
                    data: (apartments) {
                      final activeApartments = apartments.where((a) => !a.isDeleted).toList();
                      return DropdownButtonFormField<String>(
                        value: _selectedApartmentId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Apartment *',
                          hintText: 'Select apartment',
                          prefixIcon: Icon(Icons.apartment_outlined),
                        ),
                        items: activeApartments.map((apartment) {
                          return DropdownMenuItem<String>(
                            value: apartment.id,
                            child: Text(
                              '${apartment.name} - ${apartment.location}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: (value) {
                          if (value != null) {
                            final apartment = activeApartments.firstWhere((a) => a.id == value);
                            setState(() {
                              _selectedApartmentId = value;
                              _selectedApartmentName = apartment.name;
                              _selectedHubId = apartment.hubId;
                              _selectedHubName = apartment.hubName;
                              // Branch info would need to be fetched from hub or stored in apartment
                              _selectedBranchId = apartment.hubId; // Simplified for now
                              _selectedBranchName = apartment.hubName; // Simplified for now
                            });
                          }
                        },
                        validator: (value) {
                          if (value == null) {
                            return 'Apartment is required';
                          }
                          return null;
                        },
                      );
                    },
                    loading: () => const Center(child: CircularProgressIndicator()),
                    error: (error, stack) => Text(
                      'Error loading apartments: $error',
                      style: const TextStyle(color: AppColors.error),
                    ),
                  ),
                ),
                AppFormGridItem(
                  fullWidth: true,
                  child: TextFormField(
                    controller: _addressController,
                    decoration: const InputDecoration(
                      labelText: 'Address *',
                      hintText: 'Enter address',
                      prefixIcon: Icon(Icons.location_on_outlined),
                    ),
                    maxLines: 2,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Address is required';
                      }
                      return null;
                    },
                  ),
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
