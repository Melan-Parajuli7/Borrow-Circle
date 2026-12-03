import 'package:flutter_test/flutter_test.dart';

import 'package:borrowcircle/data/models/admin_chat.dart';
import 'package:borrowcircle/data/models/admin_item.dart';
import 'package:borrowcircle/data/models/admin_review.dart';
import 'package:borrowcircle/data/models/item_model.dart';
import 'package:borrowcircle/data/models/json_helpers.dart';
import 'package:borrowcircle/data/models/loan_charges_model.dart';
import 'package:borrowcircle/data/models/loan_model.dart';
import 'package:borrowcircle/data/models/message_model.dart';
import 'package:borrowcircle/data/models/paged.dart';

void main() {
  test('parseBool handles bool, int, string, and null cleanly', () {
    expect(parseBool(true), isTrue);
    expect(parseBool(false), isFalse);
    expect(parseBool(1), isTrue);
    expect(parseBool(0), isFalse);
    expect(parseBool('1'), isTrue);
    expect(parseBool('0'), isFalse);
    expect(parseBool('true'), isTrue);
    expect(parseBool('false'), isFalse);
    expect(parseBool(null, fallback: true), isTrue);
    expect(parseBool(null, fallback: false), isFalse);
  });

  test('AdminItem.fromJson parses SQLite 0/1 booleans without TypeError', () {
    final item = AdminItem.fromJson({
      'id': 1,
      'title': 'Scientific Calculator',
      'owner_id': 2,
      'owner_name': 'Nabin',
      'is_available': 1,
      'is_group_item': 0,
      'is_on_loan': 1,
    });

    expect(item.isAvailable, isTrue);
    expect(item.isGroupItem, isFalse);
    expect(item.isOnLoan, isTrue);
  });

  test('AdminChatMessage.fromJson parses SQLite 0/1 is_read without TypeError', () {
    final msg = AdminChatMessage.fromJson({
      'id': 10,
      'conversation_id': 2,
      'sender_id': 3,
      'text': 'Hello admin',
      'is_read': 1,
      'created_at': '2026-12-03T14:00:00Z',
      'sender_name': 'Nabin',
    });

    expect(msg.isRead, isTrue);
  });

  test('Paged, ItemModel, LoanModel, LoanCharges, MessageModel parse SQLite 0/1', () {
    final paged = Paged<AdminItem>.fromJson(
      {
        'items': [
          {
            'id': 1,
            'title': 'Tripod',
            'owner_id': 2,
            'owner_name': 'Nabin',
            'is_available': 1,
            'is_group_item': 0,
            'is_on_loan': 0,
          },
        ],
        'total': 1,
        'page': 1,
        'limit': 20,
        'has_more': 0,
      },
      'items',
      AdminItem.fromJson,
    );
    expect(paged.hasMore, isFalse);
    expect(paged.data.single.isAvailable, isTrue);

    final item = ItemModel.fromJson({
      'id': 1,
      'title': 'Tripod',
      'owner_id': 2,
      'owner_name': 'Nabin',
      'is_available': 1,
      'is_group_item': 1,
      'is_on_loan': 0,
    });
    expect(item.isAvailable, isTrue);
    expect(item.isGroupItem, isTrue);
    expect(item.isOnLoan, isFalse);

    final loan = LoanModel.fromJson({
      'id': 5,
      'request_id': 4,
      'item_id': 1,
      'borrower_id': 3,
      'owner_id': 2,
      'start_date': '2026-12-01',
      'end_date': '2026-12-05',
      'rental_paid': 1,
      'deposit_paid': 1,
      'insurance_paid': 0,
      'deposit_refunded': 0,
    });
    expect(loan.rentalPaid, isTrue);
    expect(loan.depositPaid, isTrue);
    expect(loan.insurancePaid, isFalse);
    expect(loan.depositRefunded, isFalse);

    final charges = LoanCharges.fromJson({
      'loan_id': 5,
      'request_id': 4,
      'rental_paid': 1,
      'deposit_paid': 0,
      'insurance_paid': 1,
      'deposit_refunded': 0,
    });
    expect(charges.rentalPaid, isTrue);
    expect(charges.depositPaid, isFalse);
    expect(charges.insurancePaid, isTrue);
    expect(charges.depositRefunded, isFalse);

    final chatMsg = MessageModel.fromJson({
      'id': 1,
      'conversation_id': 2,
      'sender_id': 3,
      'text': 'Hi',
      'is_read': 1,
      'created_at': '2026-12-03T14:00:00Z',
      'sender_name': 'Nabin',
    });
    expect(chatMsg.isRead, isTrue);
  });

  test('AdminReview.fromJson handles missing or null item_id safely', () {
    final review = AdminReview.fromJson({
      'id': 7,
      'loan_id': 3,
      'reviewer_id': 2,
      'reviewee_id': 1,
      'rating': 5,
      'comment': 'Great!',
      'item_title': 'Calculator',
      'reviewer_name': 'Sita',
      'reviewee_name': 'Nabin',
    });

    expect(review.id, 7);
    expect(review.itemId, 0);
    expect(review.rating, 5);
    expect(review.itemTitle, 'Calculator');
  });
}
