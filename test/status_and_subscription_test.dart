import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_hairstyle/core/constants/app_constants.dart';
import 'package:rebel_hairstyle/models/salon.dart';

Salon salon(String status, {DateTime? trial, DateTime? sub}) => Salon(
      id: 's',
      name: 'Test',
      ownerId: 'o',
      status: status,
      plan: status == 'active' ? 'monthly' : 'trial',
      trialEndsAt: trial,
      subscriptionEndsAt: sub,
    );

void main() {
  group('appointment status', () {
    test('pending can be confirmed, rejected or rescheduled', () {
      expect(AppStatus.actionsFor('pending'), ['confirm', 'reject', 'reschedule']);
    });
    test('confirmed can be completed or cancelled', () {
      expect(AppStatus.actionsFor('confirmed'), contains('complete'));
      expect(AppStatus.actionsFor('confirmed'), contains('cancel'));
    });
    test('finished appointments cannot be changed', () {
      expect(AppStatus.actionsFor('cancelled'), isEmpty);
      expect(AppStatus.actionsFor('rejected'), isEmpty);
      expect(AppStatus.actionsFor('completed'), ['bill']);
    });
  });

  group('subscription', () {
    final future = DateTime.now().add(const Duration(days: 5));
    final past = DateTime.now().subtract(const Duration(days: 1));
    test('trial is usable until it ends', () {
      expect(salon('trial', trial: future).isUsable, isTrue);
      expect(salon('trial', trial: past).isUsable, isFalse);
    });
    test('paid plan is usable until it ends', () {
      expect(salon('active', sub: future).isUsable, isTrue);
      expect(salon('active', sub: past).isUsable, isFalse);
    });
    test('deactivated salons are never usable', () {
      expect(salon('inactive', trial: future, sub: future).isUsable, isFalse);
    });
    test('days left', () {
      expect(salon('trial', trial: future).daysLeft, inInclusiveRange(4, 5));
      expect(salon('trial', trial: past).daysLeft, 0);
    });
  });
}
