import 'dart:io';

import 'package:coin_log/models/ScannedTransaction.dart';

/// Sends images to the image-processing backend and returns the transactions
/// it detected.
abstract class ImageTransactionService {
  factory ImageTransactionService() => MockImageTransactionService();

  Future<List<ScannedTransaction>> extractTransactions(List<File> imageFiles);
}

/// Temporary stand-in until the REST backend is available.
///
/// Returns pre-generated records with details and date/time only. The
/// transaction type is left empty for the user to select manually.
///
/// TODO: replace with an HTTP implementation that uploads [imageFiles] as
/// multipart/form-data and maps the JSON response via
/// [ScannedTransaction.fromJson].
class MockImageTransactionService implements ImageTransactionService {
  @override
  Future<List<ScannedTransaction>> extractTransactions(List<File> imageFiles) async {
    await Future.delayed(const Duration(seconds: 2));

    final currentDate = DateTime.now();
    // Sample items per image: details, time of day (hour, minute) and amount.
    final sampleMaps = [
      {'description': 'Nasi lemak & teh tarik', 'hour': 8, 'minute': 15, 'amount': 12.50},
      {'description': 'Chicken rice set', 'hour': 12, 'minute': 42, 'amount': 18.90},
      {'description': 'Transfer from Ali', 'hour': 15, 'minute': 5, 'amount': 50.00},
      {'description': 'Grocery store', 'hour': 19, 'minute': 30, 'amount': 45.00},
    ];

    final scannedTransactions = <ScannedTransaction>[];
    for (int imageIndex = 0; imageIndex < imageFiles.length; imageIndex++) {
      final imageDate = DateTime(currentDate.year, currentDate.month, currentDate.day).subtract(Duration(days: imageIndex));
      for (int itemIndex = 0; itemIndex < 3; itemIndex++) {
        final sampleMap = sampleMaps[(imageIndex + itemIndex) % sampleMaps.length];
        final dateTime = imageDate.add(Duration(hours: sampleMap['hour'] as int, minutes: sampleMap['minute'] as int));
        scannedTransactions.add(ScannedTransaction.fromJson({
          'description': sampleMap['description'],
          'amount': sampleMap['amount'],
          'date': dateTime.toIso8601String(),
          'image_index': imageIndex,
        }));
      }
    }
    return scannedTransactions;
  }
}
