// Unit tests for the deposit & insurance layer of the Flutter app:
// the money model, the JSON mapping from the API and the money formatter.
//
// Run with:  flutter test

import 'package:flutter_test/flutter_test.dart';
import 'package:borrowcircle/core/constants/app_static.dart';
import 'package:borrowcircle/data/models/loan_charges_model.dart';
import 'package:borrowcircle/data/models/loan_model.dart';
import 'package:borrowcircle/data/models/user_model.dart';
import 'package:borrowcircle/presentation/utils/format.dart';
import 'package:borrowcircle/presentation/widgets/app_widgets.dart';

/// A loan exactly as `present()` returns it after the deposit is paid.
Map<String, dynamic> loanJson({
  bool depositPaid = false,
  bool insurancePaid = false,
  bool depositRefunded = false,
  double deposit = 200,
  double insurance = 100,
  double perDay = 50,
  double rental = 350,
  int rentalDays = 7,
  bool rentalPaid = false,
}) => {
  'id': 52,
  'request_id': 58,
  'item_id': 45,
  'borrower_id': 81,
  'owner_id': 79,
  'start_date': '2026-12-02',
  'end_date': '2026-12-09',
  'status': 'active',
  'stage': 'awaiting_handover',
  'item_title': 'E2E Camera',
  'item_image': null,
  'borrower_name': 'E2E Borrower',
  'owner_name': 'E2E Owner',
  'item_value': 1000,
  'deposit_amount': deposit,
  'insurance_amount': insurance,
  'per_day_charge': perDay,
  'rental_days': rentalDays,
  'rental_total': rental,
  'rental_paid': rentalPaid,
  'rental_paid_at': rentalPaid ? '2026-12-01T10:00:00.000Z' : null,
  'deposit_paid': depositPaid,
  'insurance_paid': insurancePaid,
  'deposit_refunded': depositRefunded,
  'deposit_method': depositPaid ? 'card' : null,
  'deposit_reference': depositPaid ? 'BCPAY-ABC123' : null,
  'deposit_paid_at': depositPaid ? '2026-12-01T10:00:00.000Z' : null,
};

/// A charges body as `GET /api/loans/:id/charges` returns it.
Map<String, dynamic> chargesJson({
  bool depositPaid = false,
  bool insurancePaid = false,
  bool depositRefunded = false,
  double perDay = 50,
  double rental = 350,
  int rentalDays = 7,
  bool rentalPaid = false,
}) => {
  'loan_id': 52,
  'stage': 'awaiting_handover',
  'item_value': 1000,
  'deposit_amount': 200,
  'insurance_amount': 100,
  'per_day_charge': perDay,
  'rental_days': rentalDays,
  'rental_total': rental,
  'rental_paid': rentalPaid,
  'deposit_paid': depositPaid,
  'insurance_paid': insurancePaid,
  'deposit_refunded': depositRefunded,
  'deposit_paid_at': null,
  'insurance_paid_at': null,
  'deposit_refunded_at': null,
  'amount_due': (depositPaid ? 0 : 200) +
      (insurancePaid ? 0 : 100) +
      (rentalPaid ? 0 : rental),
};

void main() {
  // ---------------------------------------------------------------- LoanModel

  group('LoanModel deposit & insurance', () {
    test('maps every money and payment field', () {
      final loan = LoanModel.fromJson(loanJson(depositPaid: true));

      expect(loan.itemValue, 1000);
      expect(loan.depositAmount, 200);
      expect(loan.insuranceAmount, 100);
      expect(loan.perDayCharge, 50);
      expect(loan.rentalDays, 7);
      expect(loan.rentalTotal, 350);
      expect(loan.rentalPaid, isFalse);
      expect(loan.depositPaid, isTrue);
      expect(loan.insurancePaid, isFalse);
      expect(loan.depositRefunded, isFalse);
      expect(loan.depositMethod, 'card');
      expect(loan.depositReference, 'BCPAY-ABC123');
      expect(loan.depositPaidAt, isNotNull);
      expect(loan.insurancePaidAt, isNull);
      expect(loan.hasCharges, isTrue);
    });

    test('amountDue drops as each charge is settled', () {
      final none = LoanModel.fromJson(loanJson());
      expect(none.amountDue, 650);
      expect(none.chargesSettled, isFalse);

      final deposit = LoanModel.fromJson(loanJson(depositPaid: true));
      expect(deposit.amountDue, 450);

      final depositAndInsurance = LoanModel.fromJson(
        loanJson(depositPaid: true, insurancePaid: true),
      );
      expect(depositAndInsurance.amountDue, 350);
      expect(depositAndInsurance.chargesSettled, isFalse);

      final all = LoanModel.fromJson(
        loanJson(depositPaid: true, insurancePaid: true, rentalPaid: true),
      );
      expect(all.amountDue, 0);
      expect(all.chargesSettled, isTrue);
    });

    test('a loan with no charges is already settled', () {
      final free = LoanModel.fromJson(
        loanJson(deposit: 0, insurance: 0, perDay: 0, rental: 0),
      );
      expect(free.hasCharges, isFalse);
      expect(free.amountDue, 0);
      expect(free.chargesSettled, isTrue);
    });

    test('money that arrives as a string still parses', () {
      final json = loanJson();
      json['deposit_amount'] = '200.00';
      json['insurance_amount'] = '100.00';
      json['per_day_charge'] = '50.00';
      json['rental_total'] = '350.00';
      final loan = LoanModel.fromJson(json);
      expect(loan.depositAmount, 200);
      expect(loan.insuranceAmount, 100);
      expect(loan.perDayCharge, 50);
      expect(loan.rentalTotal, 350);
    });

    test('toJson round-trips through fromJson', () {
      final original = LoanModel.fromJson(loanJson(depositPaid: true));
      final copy = LoanModel.fromJson(original.toJson());
      expect(copy.depositAmount, original.depositAmount);
      expect(copy.insuranceAmount, original.insuranceAmount);
      expect(copy.depositPaid, original.depositPaid);
      expect(copy.depositReference, original.depositReference);
      expect(copy.perDayCharge, original.perDayCharge);
      expect(copy.rentalTotal, original.rentalTotal);
      expect(copy.rentalDays, original.rentalDays);
    });

    test('the per-day rent shows on both roles the same way', () {
      final loan = LoanModel.fromJson(loanJson());

      // The card line reads: deposit + rent + insurance, whatever the role.
      expect(loan.hasRental, isTrue);
      expect(loan.totalCharges, 650);
      expect(loan.perDayCharge * loan.rentalDays, loan.rentalTotal);
    });
  });

  // ------------------------------------------------------------- LoanCharges

  group('LoanCharges', () {
    test('maps the API quote', () {
      final charges = LoanCharges.fromJson(chargesJson());
      expect(charges.loanId, 52);
      expect(charges.itemValue, 1000);
      expect(charges.depositAmount, 200);
      expect(charges.insuranceAmount, 100);
      expect(charges.perDayCharge, 50);
      expect(charges.rentalDays, 7);
      expect(charges.rentalTotal, 350);
      expect(charges.totalAmount, 650);
      expect(charges.amountDue, 650);
      expect(charges.stage, 'awaiting_handover');
    });

    test('the deposit can be paid straight away', () {
      final charges = LoanCharges.fromJson(chargesJson());
      expect(charges.canPayDeposit, isTrue);
      expect(charges.canPayInsurance, isFalse, reason: 'needs the deposit first');
      expect(charges.canPayRental, isFalse, reason: 'needs the deposit first');
    });

    test('the insurance unlocks only after the deposit', () {
      final afterDeposit = LoanCharges.fromJson(
        chargesJson(depositPaid: true),
      );
      expect(afterDeposit.canPayDeposit, isFalse);
      expect(afterDeposit.canPayInsurance, isTrue);
      expect(afterDeposit.canPayRental, isTrue);
      expect(afterDeposit.amountDue, 450);

      final all = LoanCharges.fromJson(
        chargesJson(depositPaid: true, insurancePaid: true, rentalPaid: true),
      );
      expect(all.canPayInsurance, isFalse);
      expect(all.canPayRental, isFalse);
      expect(all.amountDue, 0);
      expect(all.hasCharges, isTrue);
    });

    test('the rent is the per-day rate times the days', () {
      final weekend = LoanCharges.fromJson(
        chargesJson(perDay: 50, rentalDays: 2, rental: 100),
      );
      expect(weekend.perDayCharge, 50);
      expect(weekend.rentalDays, 2);
      expect(weekend.rentalTotal, 100);
      expect(weekend.totalAmount, 400);
    });

    test('a loan without rent never mentions it', () {
      final charges = LoanCharges.fromJson(
        chargesJson(perDay: 0, rental: 0),
      );
      expect(charges.hasRental, isFalse);
      expect(charges.canPayRental, isFalse);
      expect(charges.totalAmount, 300);
    });

    test('refundPending is true once paid and not yet released', () {
      expect(
        LoanCharges.fromJson(chargesJson()).refundPending,
        isFalse,
        reason: 'nothing was paid',
      );
      expect(
        LoanCharges.fromJson(chargesJson(depositPaid: true)).refundPending,
        isTrue,
      );
      expect(
        LoanCharges.fromJson(
          chargesJson(depositPaid: true, depositRefunded: true),
        ).refundPending,
        isFalse,
      );
    });

    test('a zero-value item returns an empty quote', () {
      final charges = LoanCharges.fromJson({
        'loan_id': 1,
        'item_value': 0,
        'deposit_amount': 0,
        'insurance_amount': 0,
        'deposit_paid': false,
        'insurance_paid': false,
        'deposit_refunded': false,
        'amount_due': 0,
      });
      expect(charges.hasCharges, isFalse);
      expect(charges.canPayDeposit, isFalse);
      expect(charges.canPayInsurance, isFalse);
      expect(charges.totalAmount, 0);
    });
  });

  // --------------------------------------------------------------- Fmt.money

  group('Fmt.money', () {
    test('formats plain amounts', () {
      expect(Fmt.money(200), 'Rs 200.00');
      expect(Fmt.money(0), 'Rs 0.00');
      expect(Fmt.money(100), 'Rs 100.00');
    });

    test('groups thousands', () {
      expect(Fmt.money(1234.5), 'Rs 1,234.50');
      expect(Fmt.money(1234567.89), 'Rs 1,234,567.89');
    });

    test('always keeps two decimals', () {
      expect(Fmt.money(7.3), 'Rs 7.30');
      expect(Fmt.money(36.68), 'Rs 36.68');
    });

    test('moneyShort drops the decimals', () {
      expect(Fmt.moneyShort(1234.5), 'Rs 1,235');
      expect(Fmt.moneyShort(200), 'Rs 200');
    });
  });

  group('eSewa & wallet balance support', () {
    test('kPaymentMethods includes eSewa alongside wallet, card, and bank', () {
      final values = kPaymentMethods.map((m) => m.value).toList();
      expect(values, containsAll(['esewa', 'wallet', 'card', 'bank']));
      expect(AppStatic.pretty('esewa'), 'eSewa');
    });

    test('UserModel parses wallet_balance cleanly', () {
      final u = UserModel.fromJson({
        'id': 10,
        'full_name': 'Nabin',
        'email': 'nabin@study.beds.ac.uk',
        'wallet_balance': 4500.5,
      });
      expect(u.walletBalance, 4500.5);
      expect(u.copyWith(walletBalance: 1200).walletBalance, 1200);
    });
  });
}
