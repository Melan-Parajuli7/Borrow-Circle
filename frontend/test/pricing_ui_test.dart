// Unit tests for the lister-pricing layer of the Flutter app:
// the pricing fields on ItemModel, the cost-estimate maths (which mirrors the
// backend calculateLoanCharges helper), the pricing validators and the money
// widgets used by the list / details / request screens.
//
// Run with:  flutter test

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:borrowcircle/core/constants/app_static.dart';
import 'package:borrowcircle/data/models/item_model.dart';
import 'package:borrowcircle/presentation/utils/validators.dart';
import 'package:borrowcircle/presentation/widgets/app_widgets.dart';

/// An item body as `GET /api/items/:id` returns it, with the prices a lister
/// set. Anything left out counts as "not set" (0 / per_loan).
Map<String, dynamic> itemJson({
  int id = 45,
  String title = 'E2E Camera',
  double? itemValue = 1000,
  double? depositAmount = 200,
  double? perDayCharge = 50,
  double? insuranceAmount = 100,
  String? insuranceType = 'per_loan',
}) => {
  'id': id,
  'title': title,
  'description': 'Mirrorless body',
  'image_url': null,
  'category': 'Electronics',
  'condition': 'good',
  'owner_id': 79,
  'is_group_item': false,
  'group_name': null,
  'is_available': true,
  'owner_name': 'E2E Owner',
  'owner_avatar': null,
  'created_at': '2026-12-01T10:00:00.000Z',
  // null-aware entries: an omitted key means "not set" on the item.
  'item_value': ?itemValue,
  'deposit_amount': ?depositAmount,
  'per_day_charge': ?perDayCharge,
  'insurance_amount': ?insuranceAmount,
  'insurance_type': ?insuranceType,
};

void main() {
  // ---------------------------------------------------------------- ItemModel

  group('ItemModel pricing fields', () {
    test('maps every price the lister set', () {
      final item = ItemModel.fromJson(itemJson());

      expect(item.itemValue, 1000);
      expect(item.depositAmount, 200);
      expect(item.perDayCharge, 50);
      expect(item.insuranceAmount, 100);
      expect(item.insuranceType, 'per_loan');
      expect(item.isFree, isFalse);
    });

    test('missing prices default to 0 / per_loan and read as free', () {
      final item = ItemModel.fromJson(
        itemJson(
          itemValue: null,
          depositAmount: null,
          perDayCharge: null,
          insuranceAmount: null,
          insuranceType: null,
        ),
      );

      expect(item.itemValue, 0);
      expect(item.depositAmount, 0);
      expect(item.perDayCharge, 0);
      expect(item.insuranceAmount, 0);
      expect(item.insuranceType, 'per_loan');
      expect(item.isFree, isTrue);
    });

    test('toJson and copyWith carry the prices back', () {
      final item = ItemModel.fromJson(itemJson());

      expect(item.toJson()['item_value'], 1000);
      expect(item.toJson()['deposit_amount'], 200);
      expect(item.toJson()['per_day_charge'], 50);
      expect(item.toJson()['insurance_amount'], 100);
      expect(item.toJson()['insurance_type'], 'per_loan');

      final edited = item.copyWith(perDayCharge: 75, insuranceType: 'per_day');
      expect(edited.perDayCharge, 75);
      expect(edited.insuranceType, 'per_day');
      expect(edited.depositAmount, 200); // untouched
      expect(edited.title, item.title);
    });
  });

  // -------------------------------------------------- estimateCharges mirror

  group('ItemModel.estimateCharges', () {
    test('adds up deposit + rental + per_loan insurance', () {
      // The plan's example: 7 days x Rs 50 + Rs 200 + Rs 100.
      final item = ItemModel.fromJson(
        itemJson(insuranceType: 'per_loan'),
      );

      final e = item.estimateCharges(7);

      expect(e.days, 7);
      expect(e.depositAmount, 200);
      expect(e.rentalTotal, 350);
      expect(e.insuranceAmount, 100);
      expect(e.totalAmount, 650);
      expect(e.insuranceBasis, 'per_loan');
      expect(e.hasCharges, isTrue);
    });

    test('per_day insurance multiplies by every day', () {
      final item = ItemModel.fromJson(
        itemJson(insuranceAmount: 10, insuranceType: 'per_day'),
      );

      final e = item.estimateCharges(8);

      // 10 x 8 = 80; rental 50 x 8 = 400.
      expect(e.insuranceAmount, 80);
      expect(e.rentalTotal, 400);
      expect(e.totalAmount, 680); // 200 + 400 + 80
      expect(e.insuranceBasis, 'per_day');
    });

    test('per_week insurance rounds the days up to whole weeks', () {
      final item = ItemModel.fromJson(
        itemJson(insuranceAmount: 30, insuranceType: 'per_week'),
      );

      expect(item.estimateCharges(7).insuranceAmount, 30); // exactly 1 week
      expect(item.estimateCharges(8).insuranceAmount, 60); // 1.14 -> 2 weeks
      expect(item.estimateCharges(1).insuranceAmount, 30); // min 1 week
    });

    test('a price left at 0 falls back to the legacy rates', () {
      // deposit 0 -> 20% of 1000 = 200; insurance 0 -> 5% per week of 1000.
      final item = ItemModel.fromJson(
        itemJson(depositAmount: 0, insuranceAmount: 0),
      );

      final e = item.estimateCharges(8);

      expect(e.depositAmount, 200);
      expect(e.insuranceAmount, 100); // 2 weeks x 5% of 1000
      expect(e.rentalTotal, 400);
      expect(e.totalAmount, 700);
    });

    test('lister prices win over the legacy fallback', () {
      final item = ItemModel.fromJson(
        itemJson(depositAmount: 100, insuranceAmount: 25),
      );

      final e = item.estimateCharges(3);

      expect(e.depositAmount, 100); // not 20% of 1000
      expect(e.insuranceAmount, 25); // per_loan, not 5% per week
    });

    test('a loan shorter than a day is still one day', () {
      final item = ItemModel.fromJson(itemJson());

      expect(item.estimateCharges(0).days, 1);
      expect(item.estimateCharges(-3).days, 1);
    });

    test('a free item only owes the legacy fallback on a live loan', () {
      final free = ItemModel.fromJson(
        itemJson(
          itemValue: null,
          depositAmount: null,
          perDayCharge: null,
          insuranceAmount: null,
        ),
      );

      // Nothing set -> the listing reads as free.
      expect(free.isFree, isTrue);
      // The estimate keeps mirroring the backend: 0 value -> 0 charges.
      final e = free.estimateCharges(4);
      expect(e.totalAmount, 0);
      expect(e.hasCharges, isFalse);
    });
  });

  // -------------------------------------------------------------- Validators

  group('Validators pricing', () {
    test('priceField treats empty as "not set" but rejects negatives', () {
      expect(Validators.priceField(''), isNull);
      expect(Validators.priceField(null), isNull);
      expect(Validators.priceField('-1'), 'Amount must be 0 or more');
      expect(Validators.priceField('nope'), 'Enter a number');
      expect(Validators.priceField('0'), isNull);
      expect(Validators.priceField('49.99'), isNull);
      expect(
        Validators.priceField('-2', 'Deposit amount'),
        'Deposit amount must be 0 or more',
      );
      expect(
        Validators.priceField('10000000'),
        'Amount looks too large',
      );
    });
  });

  // ------------------------------------------------------------------ AppStatic

  group('AppStatic pricing helpers', () {
    test('uses the Rs. prefix for every amount', () {
      expect(AppStatic.currencySymbol, 'Rs.');
      expect(AppStatic.maxPrice, 9999999.99);
    });
  });

  // ---------------------------------------------------------------- Widgets

  group('PricingField widget', () {
    testWidgets('labels the amount with the Rs. prefix', (tester) async {
      final controller = TextEditingController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PricingField(controller: controller, label: 'Deposit Amount'),
          ),
        ),
      );

      expect(find.text('Deposit Amount (optional)'), findsOneWidget);
      expect(find.text('${AppStatic.currencySymbol} '), findsOneWidget);
      // TextFormField hands its params to the inner TextField.
      final input = tester.widget<TextField>(
        find.descendant(
          of: find.byType(TextFormField),
          matching: find.byType(TextField),
        ),
      );
      expect(
        input.keyboardType,
        const TextInputType.numberWithOptions(decimal: true),
      );
      controller.dispose();
    });

    testWidgets('marks required fields with a star', (tester) async {
      final controller = TextEditingController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PricingField(
              controller: controller,
              label: 'Deposit Amount',
              required: true,
            ),
          ),
        ),
      );

      expect(find.text('Deposit Amount *'), findsOneWidget);
      controller.dispose();
    });
  });

  group('ItemPricingCard widget', () {
    testWidgets('reads as free when no prices are set', (tester) async {
      final item = ItemModel.fromJson(
        itemJson(
          itemValue: null,
          depositAmount: null,
          perDayCharge: null,
          insuranceAmount: null,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ItemPricingCard(item: item)),
        ),
      );

      expect(find.text('Free to borrow'), findsOneWidget);
      expect(find.text('Pricing'), findsNothing);
    });

    testWidgets('shows every price the lister set', (tester) async {
      final item = ItemModel.fromJson(itemJson());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ItemPricingCard(item: item)),
        ),
      );

      expect(find.text('Pricing'), findsOneWidget);
      expect(find.text('Per day'), findsOneWidget);
      expect(find.text('Deposit'), findsOneWidget);
      expect(find.text('Insurance'), findsOneWidget);
      expect(find.text('Rs 50.00'), findsOneWidget);
      expect(find.text('Rs 200.00'), findsOneWidget);
      expect(find.text('Rs 100.00'), findsOneWidget);
    });
  });

  group('CostEstimateCard widget', () {
    testWidgets('breaks the total down into deposit, rental, insurance',
        (tester) async {
      final item = ItemModel.fromJson(itemJson(insuranceType: 'per_loan'));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CostEstimateCard(estimate: item.estimateCharges(7)),
          ),
        ),
      );

      expect(find.text('Estimated costs'), findsOneWidget);
      expect(find.text('7 days'), findsOneWidget);
      expect(find.text('Deposit'), findsOneWidget);
      expect(find.text('Rental'), findsOneWidget);
      expect(find.text('Insurance'), findsOneWidget);
      expect(find.text('Total due'), findsOneWidget);
      expect(find.text('Rs 650.00'), findsOneWidget);
      expect(
        find.text('One-time fee, covers damage while the item is out'),
        findsOneWidget,
      );
    });

    testWidgets('per-day insurance says it is charged per day', (tester) async {
      final item = ItemModel.fromJson(
        itemJson(insuranceAmount: 10, insuranceType: 'per_day'),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CostEstimateCard(estimate: item.estimateCharges(3)),
          ),
        ),
      );

      expect(find.text('Charged for each of the 3 days'), findsOneWidget);
    });
  });
}