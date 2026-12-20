import 'package:coin_log/models/Record.dart';

/// A transaction read from an uploaded screenshot by the image-processing backend.
///
/// This is a draft: the backend only reports what it sees in the image
/// (details, date/time and amount). The user picks the transaction type,
/// category and account manually before it is turned into a [Record_].
class ScannedTransaction {
  /// [RecordType.expense.name], [RecordType.income.name] or
  /// [RecordType.transfer.name], chosen by the user. Null until the user has selected it.
  String? type;

  /// Always positive; [isMoneyOut] keeps the direction shown in the image.
  double amount;

  /// The image shows money going out (a negative amount). Only a hint for the
  /// user: the type is still chosen manually.
  bool isMoneyOut;

  /// Date and time of the transaction as shown in the image.
  DateTime date;

  /// Details of the item as shown in the image (merchant, item name, etc.).
  String? description;

  /// The wallet's own label for the transaction, e.g. "DuitNow QR", "Food" or "Top-up".
  String? walletTransactionType;

  /// Index of the uploaded image this transaction was read from.
  int? sourceImageIndex;

  // Local, user-editable state (not part of the API payload)
  int? transactionCategoryId;

  /// The account the money comes from, or the only account for an expense or income.
  int? accountId;

  /// The account the money goes to. Only used for a transfer.
  int? destinationAccountId;
  bool isSelected;

  /// Same date, amount and details as a transaction from another image, e.g.
  /// from overlapping screenshots. Unselected so it is not saved twice.
  bool isDuplicate;

  ScannedTransaction({
    this.type,
    required this.amount,
    this.isMoneyOut = true,
    required this.date,
    this.description,
    this.walletTransactionType,
    this.sourceImageIndex,
    this.transactionCategoryId,
    this.accountId,
    this.destinationAccountId,
    this.isSelected = true,
    this.isDuplicate = false,
  });

  /// Maps one item of the backend's `transactions` list (TransactionDto).
  factory ScannedTransaction.fromJson(Map<String, dynamic> json, int sourceImageIndex) {
    // The backend sends the amount as a decimal string, e.g. "-17.25".
    final signedAmount = double.parse(json['amount'].toString());
    return ScannedTransaction(
      amount: signedAmount.abs(),
      isMoneyOut: signedAmount < 0,
      // Sent without a time zone, as shown in the image, so it is read as local time.
      date: DateTime.parse(json['transacted_at'] as String).toLocal(),
      description: json['description'] as String?,
      walletTransactionType: json['type'] as String?,
      sourceImageIndex: sourceImageIndex,
    );
  }
}
