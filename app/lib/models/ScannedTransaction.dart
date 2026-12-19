import 'package:coin_log/models/Record.dart';

/// A transaction detected from an uploaded image by the image-processing backend.
///
/// This is a draft: the backend only reports what it sees in the image
/// (details, date/time and amount). The user picks the transaction type,
/// category and account manually before it is turned into a [Record_].
class ScannedTransaction {
  /// [RecordType.expense.name] or [RecordType.income.name], chosen by the user.
  /// Null until the user has selected it.
  String? type;
  double amount;

  /// Date and time of the transaction as shown in the image.
  DateTime date;

  /// Details of the item as shown in the image (merchant, item name, etc.).
  String? description;

  /// Index of the uploaded image this transaction was detected in.
  int? sourceImageIndex;

  // Local, user-editable state (not part of the API payload)
  int? transactionCategoryId;
  int? accountId;
  bool isSelected;

  ScannedTransaction({
    this.type,
    required this.amount,
    required this.date,
    this.description,
    this.sourceImageIndex,
    this.transactionCategoryId,
    this.accountId,
    this.isSelected = true,
  });

  factory ScannedTransaction.fromJson(Map<String, dynamic> json) {
    return ScannedTransaction(
      amount: (json['amount'] as num).toDouble().abs(),
      date: DateTime.tryParse(json['date'] ?? '') ?? DateTime.now(),
      description: json['description'],
      sourceImageIndex: json['image_index'],
    );
  }
}
