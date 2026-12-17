import 'dart:async';

import 'package:f2c/features/admin/models/customer_model.dart';
import 'package:f2c/features/authentication/models/user_model.dart';
import 'package:f2c/features/authentication/providers/auth_providers.dart';
import 'package:f2c/features/customer/providers/customer_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Regression: right after login the dashboard flashed "Customer profile
  // not found" because this provider reported `null` (no customer) while
  // the signed-in user was still loading.
  test('stays loading while the signed-in user is still loading', () async {
    final user = Completer<UserModel?>();
    final container = ProviderContainer(
      overrides: [
        currentUserProvider.overrideWith((ref) => user.future),
      ],
    );
    addTearDown(container.dispose);

    final states = <AsyncValue<CustomerModel?>>[];
    container.listen<AsyncValue<CustomerModel?>>(
      currentCustomerProvider,
      (_, next) => states.add(next),
      fireImmediately: true,
    );

    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(states, isNotEmpty);
    expect(
      states.every((s) => s.isLoading && !s.hasValue),
      isTrue,
      reason: 'no "customer not found" (data: null) before the user is known',
    );

    // Once the user resolves to "nobody signed in", null is the right answer.
    user.complete(null);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final last = container.read(currentCustomerProvider);
    expect(last.hasValue, isTrue);
    expect(last.value, isNull);
  });
}
