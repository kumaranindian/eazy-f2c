import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:f2c/core/widgets/app_ui.dart';
import 'package:f2c/features/admin/models/hub_model.dart';
import 'package:f2c/features/admin/providers/hub_providers.dart';
import 'package:f2c/features/admin/providers/branch_providers.dart';
import 'package:f2c/features/authentication/providers/auth_providers.dart';

class AddHubDialog extends ConsumerStatefulWidget {
  const AddHubDialog({super.key});

  @override
  ConsumerState<AddHubDialog> createState() => _AddHubDialogState();
}

class _AddHubDialogState extends ConsumerState<AddHubDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  String? _selectedBranchId;
  String? _selectedBranchName;
  bool _isActive = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedBranchId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a branch'),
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

      final hub = HubModel(
        id: '',
        name: _nameController.text.trim(),
        branchId: _selectedBranchId!,
        branchName: _selectedBranchName!,
        isActive: _isActive,
        isDeleted: false,
        createdAt: DateTime.now(),
        createdBy: user.id,
        apartmentCount: 0,
      );

      final repository = ref.read(hubRepositoryProvider);
      await repository.createHub(hub, user.id, user.role);

      // Refresh stats to update metrics
      ref.invalidate(hubStatsProvider);

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('HUB created successfully'),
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
    final branchesAsync = ref.watch(branchesStreamProvider);

    return AppDialog(
      title: 'Add New HUB',
      subtitle: 'Create a HUB under a branch',
      icon: Icons.hub_outlined,
      maxWidth: 600,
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
          label: Text(_isLoading ? 'Creating...' : 'Create HUB'),
        ),
      ],
      child: Form(
        key: _formKey,
        child: AppFormGrid(
          children: [
            AppFormGridItem(
              fullWidth: true,
              child: TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'HUB Name *',
                  hintText: 'Enter HUB name',
                  prefixIcon: Icon(Icons.business_outlined),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'HUB name is required';
                  }
                  return null;
                },
              ),
            ),
            branchesAsync.when(
              data: (branches) {
                final activeBranches = branches.where((b) => !b.isDeleted).toList();
                return DropdownButtonFormField<String>(
                  value: _selectedBranchId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Branch *',
                    hintText: 'Select branch',
                    prefixIcon: Icon(Icons.account_tree_outlined),
                  ),
                  items: activeBranches.map((branch) {
                    return DropdownMenuItem<String>(
                      value: branch.id,
                      child: Text(branch.name, overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      final branch = activeBranches.firstWhere((b) => b.id == value);
                      setState(() {
                        _selectedBranchId = value;
                        _selectedBranchName = branch.name;
                      });
                    }
                  },
                  validator: (value) {
                    if (value == null) {
                      return 'Branch is required';
                    }
                    return null;
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => Text(
                'Error loading branches: $error',
                style: const TextStyle(color: AppColors.error),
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
      ),
    );
  }
}
