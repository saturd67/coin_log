import 'dart:io';

import 'package:coin_log/constants/IconMap.dart';
import 'package:coin_log/constants/WeekMap.dart';
import 'package:coin_log/main.dart';
import 'package:coin_log/models/Account.dart';
import 'package:coin_log/models/Record.dart';
import 'package:coin_log/dto/ScannedTransaction.dart';
import 'package:coin_log/models/TransactionCategory.dart';
import 'package:coin_log/services/AccountService.dart';
import 'package:coin_log/services/BackendConnectionService.dart';
import 'package:coin_log/services/ImageTransactionService.dart';
import 'package:coin_log/services/RecordService.dart';
import 'package:coin_log/services/TransactionCategoryService.dart';
import 'package:coin_log/shared_widgets/showConfirmationDialog.dart';
import 'package:coin_log/shared_widgets/switch_button.dart';
import 'package:coin_log/shared_widgets/themed_toast.dart';
import 'package:coin_log/utils/DateTimeFormatter.dart';
import 'package:coin_log/views/app_frame/record_list.dart';
import 'package:coin_log/views/base_view.dart';
import 'package:coin_log/views/record_details.dart';
import 'package:coin_log/views/settings/backend_connection_details.dart';
import 'package:coin_log/router/RouterUtils.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:logging/logging.dart';

enum _ImportStage { picking, processing, review }

class RecordImageImport extends StatefulWidget implements BaseView {
  static const classNameValue = 'RecordImageImport';

  @override
  String get className => classNameValue;

  const RecordImageImport({super.key});

  @override
  State<RecordImageImport> createState() => _RecordImageImportState();
}

class _RecordImageImportState extends State<RecordImageImport> {
  final _log = Logger('RecordImageImport');

  final ImageTransactionService _imageTransactionService =
      ImageTransactionService();
  final TransactionCategoryService _transactionCategoryService =
      TransactionCategoryService();
  final AccountService _accountService = AccountService();
  final BackendConnectionService _backendConnectionService =
      BackendConnectionService();
  final RecordService _recordService = RecordService();

  static const int _maxImages = 10;

  _ImportStage _importStage = _ImportStage.picking;
  final List<File> _imageFiles = [];
  WalletType _walletType = WalletType.tngEWallet;
  List<ScannedTransaction> _scannedTransactions = [];

  int _processedImageCount = 0;

  /// Increased on every run and on cancel, so a cancelled run that is still
  /// waiting for the server knows to drop its results.
  int _processingRunNumber = 0;
  bool _isSaving = false;

  List<TransactionCategory> _transactionCategories = [];
  List<Account> _accounts = [];

  @override
  void initState() {
    super.initState();
    _loadLookups();
  }

  Future<void> _loadLookups() async {
    final (transactionCategories, accounts) = await (
      _transactionCategoryService.listByIsClosed(false),
      _accountService.listByIsClosed(false),
    ).wait;

    setState(() {
      _transactionCategories = transactionCategories;
      _accounts = accounts;
    });
  }

  TransactionCategory? _findTransactionCategory(int? transactionCategoryId) {
    if (transactionCategoryId == null) return null;
    return _transactionCategories
        .where((transactionCategory) =>
            transactionCategory.identifier == transactionCategoryId)
        .firstOrNull;
  }

  // ---------------------------------------------------------------------------
  // Image picking
  // ---------------------------------------------------------------------------

  void _addImages(List<File> imageFiles) {
    setState(() {
      _imageFiles.addAll(imageFiles);
    });
  }

  void _removeImage(int index) {
    setState(() {
      _imageFiles.removeAt(index);
    });
  }

  // ---------------------------------------------------------------------------
  // Processing
  // ---------------------------------------------------------------------------

  /// Sends the images to the backend one at a time (it reads them slowly, so
  /// sending them together would not be faster), showing progress as it goes.
  Future<void> _processImages() async {
    final backendConnection = await _backendConnectionService.find();
    if (!mounted) return;
    if (backendConnection.apiKey.isEmpty) {
      await _offerBackendConnectionSettings(
          "Image import needs the Coin Log Reader server, which is not set up yet.");
      return;
    }

    final imageFiles = List.of(_imageFiles);
    final walletType = _walletType;
    final processingRunNumber = ++_processingRunNumber;
    bool isRunStopped() =>
        !mounted || processingRunNumber != _processingRunNumber;

    setState(() {
      _importStage = _ImportStage.processing;
      _processedImageCount = 0;
    });

    final scannedTransactions = <ScannedTransaction>[];
    final imageErrorMessages = <String>[];

    for (int imageIndex = 0; imageIndex < imageFiles.length; imageIndex++) {
      try {
        scannedTransactions.addAll(
            await _imageTransactionService.extractTransactions(
                backendConnection,
                walletType,
                imageFiles[imageIndex],
                imageIndex));
      } on ImageTransactionException catch (e) {
        if (isRunStopped()) return;
        if (!e.isImageError) {
          // The server, its address or the API key is the problem: the other images would fail too.
          _log.warning("Stopped processing images", e);
          setState(() {
            _importStage = _ImportStage.picking;
          });
          await _offerBackendConnectionSettings(e.message);
          return;
        }
        _log.warning("Failed to read image ${imageIndex + 1}", e);
        imageErrorMessages.add("Image ${imageIndex + 1}: ${e.message}");
      }

      if (isRunStopped()) return;
      setState(() {
        _processedImageCount = imageIndex + 1;
      });
    }

    if (scannedTransactions.isEmpty) {
      ThemedToast.showToast(imageErrorMessages.isNotEmpty
          ? imageErrorMessages.first
          : "No transactions were found. Check that the screenshots are from ${walletType.name}.");
      setState(() {
        _importStage = _ImportStage.picking;
      });
      return;
    }

    if (imageErrorMessages.isNotEmpty) {
      ThemedToast.showToast(
          "${imageErrorMessages.length} image(s) could not be read. ${imageErrorMessages.first}");
    }

    final defaultAccount =
        _accounts.where((account) => account.isDefault).firstOrNull ??
            _accounts.firstOrNull;
    for (final scannedTransaction in scannedTransactions) {
      scannedTransaction.accountId = defaultAccount?.identifier;
    }
    _markDuplicates(scannedTransactions);

    setState(() {
      _scannedTransactions = scannedTransactions;
      _importStage = _ImportStage.review;
    });
  }

  void _cancelProcessing() {
    setState(() {
      _processingRunNumber++;
      _importStage = _ImportStage.picking;
    });
  }

  /// Unselects transactions that already appeared in an earlier image, e.g.
  /// from overlapping screenshots. Identical transactions in the same image
  /// are kept, as they are separate items.
  void _markDuplicates(List<ScannedTransaction> scannedTransactions) {
    final firstImageIndexByDuplicateKey = <String, int?>{};
    for (final scannedTransaction in scannedTransactions) {
      final duplicateKey = [
        scannedTransaction.date.toIso8601String(),
        scannedTransaction.isMoneyOut,
        scannedTransaction.amount.toStringAsFixed(2),
        scannedTransaction.description?.trim().toLowerCase(),
      ].join("|");
      final firstImageIndex = firstImageIndexByDuplicateKey.putIfAbsent(
          duplicateKey, () => scannedTransaction.sourceImageIndex);
      if (firstImageIndex != scannedTransaction.sourceImageIndex) {
        scannedTransaction.isDuplicate = true;
        scannedTransaction.isSelected = false;
      }
    }
  }

  Future<void> _offerBackendConnectionSettings(String message) async {
    await showConfirmationDialog(
      context,
      "$message\n\nOpen Backend Connection settings?",
      () async {
        if (!mounted) return;
        await Navigator.of(context)
            .push(RouterUtils.createRoute(const BackendConnectionDetails()));
      },
      () {},
    );
  }

  // ---------------------------------------------------------------------------
  // Review
  // ---------------------------------------------------------------------------

  int get _selectedCount => _scannedTransactions
      .where((scannedTransaction) => scannedTransaction.isSelected)
      .length;

  /// Groups transaction indexes by day (newest first), mirroring the Records list.
  Map<DateTime, List<int>> _groupedByDay() {
    final indexes = List.generate(_scannedTransactions.length, (i) => i)
      ..sort((firstIndex, secondIndex) => _scannedTransactions[secondIndex]
          .date
          .compareTo(_scannedTransactions[firstIndex].date));

    final transactionIndexesByDay = <DateTime, List<int>>{};
    for (final index in indexes) {
      final dateTime = _scannedTransactions[index].date;
      transactionIndexesByDay
          .putIfAbsent(
              DateTime(dateTime.year, dateTime.month, dateTime.day), () => [])
          .add(index);
    }
    return transactionIndexesByDay;
  }

  bool _isComplete(ScannedTransaction scannedTransaction) {
    if (scannedTransaction.type == null ||
        scannedTransaction.accountId == null ||
        scannedTransaction.amount <= 0) {
      return false;
    }
    if (scannedTransaction.type == RecordType.transfer.name) {
      return scannedTransaction.destinationAccountId != null &&
          scannedTransaction.destinationAccountId !=
              scannedTransaction.accountId;
    }
    return scannedTransaction.transactionCategoryId != null;
  }

  void _updateTransaction(int index, Record_ editedRecord) {
    final scannedTransaction = _scannedTransactions[index];
    setState(() {
      scannedTransaction.type = editedRecord.type;
      scannedTransaction.amount = editedRecord.amount;
      scannedTransaction.date = editedRecord.date;
      scannedTransaction.description = editedRecord.description;
      scannedTransaction.transactionCategoryId =
          editedRecord.transactionCategoryId;
      scannedTransaction.accountId = editedRecord.sourceAccountId;
      scannedTransaction.destinationAccountId =
          editedRecord.destinationAccountId;
    });
  }

  void _changeType(int index, String type) {
    final scannedTransaction = _scannedTransactions[index];
    if (type == scannedTransaction.type) return;

    setState(() {
      scannedTransaction.type = type;
      // A category belongs to one type, so drop it when the type changes.
      if (_findTransactionCategory(scannedTransaction.transactionCategoryId)
              ?.type !=
          type) {
        scannedTransaction.transactionCategoryId = null;
      }
      // Only a transfer has a "To" account.
      if (type != RecordType.transfer.name) {
        scannedTransaction.destinationAccountId = null;
      }
    });
  }

  Future<void> _saveSelected() async {
    final selectedScannedTransactions = _scannedTransactions
        .where((scannedTransaction) => scannedTransaction.isSelected)
        .toList();

    if (selectedScannedTransactions.isEmpty) {
      ThemedToast.showToast("No transactions selected.");
      return;
    }

    final incomplete = selectedScannedTransactions
        .where((scannedTransaction) => !_isComplete(scannedTransaction))
        .length;
    if (incomplete > 0) {
      ThemedToast.showToast(
          "$incomplete selected transaction(s) need a type, category, account (From and To for a transfer) or amount.");
      return;
    }

    final records = selectedScannedTransactions
        .map((scannedTransaction) => Record_(
              date: scannedTransaction.date,
              description: scannedTransaction.description,
              type: scannedTransaction.type!,
              amount: scannedTransaction.amount,
              transactionCategoryId:
                  scannedTransaction.type == RecordType.transfer.name
                      ? null
                      : scannedTransaction.transactionCategoryId,
              sourceAccountId: scannedTransaction.accountId,
              destinationAccountId: scannedTransaction.destinationAccountId,
            ))
        .toList();

    setState(() {
      _isSaving = true;
    });

    try {
      await _recordService.saveRecords(records);
    } catch (e) {
      _log.severe(
          "Failed to save ${records.length} records imported from images", e);
      if (!mounted) return;
      setState(() {
        _isSaving = false;
      });
      ThemedToast.showToast(
          "Failed to save the transactions. No changes were made.");
      return;
    }
    _log.info("Saved ${records.length} records imported from images");

    if (!mounted) return;
    ThemedToast.showToast("Saved ${records.length} transaction(s).");

    // The record list opens on the most recent saved record's month.
    final latestDate = records.map((record) => record.date).reduce(
        (firstDate, secondDate) =>
            firstDate.isAfter(secondDate) ? firstDate : secondDate);
    Navigator.of(context).pop(["reload", latestDate]);
  }

  Future<void> _confirmDiscard() async {
    await showConfirmationDialog(
      context,
      "Discard the detected transactions?",
      () {
        if (mounted) Navigator.of(context).pop();
      },
      () {},
    );
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _importStage == _ImportStage.picking,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_importStage == _ImportStage.processing) _cancelProcessing();
        if (_importStage == _ImportStage.review && !_isSaving)
          _confirmDiscard();
      },
      child: SafeArea(
        child: Scaffold(
          appBar: AppBar(
            shadowColor: Theme.of(context).colorScheme.surface,
            backgroundColor: Theme.of(context).colorScheme.primary,
            title: Text(_importStage == _ImportStage.review
                ? "Review Transactions"
                : "Import from Images"),
          ),
          body: Container(
            color: Theme.of(context).colorScheme.secondary,
            child: switch (_importStage) {
              _ImportStage.picking => _RecordImageImportPickingStage(
                  imageFiles: _imageFiles,
                  maxImages: _maxImages,
                  walletType: _walletType,
                  onWalletTypeChanged: (walletType) {
                    setState(() {
                      _walletType = walletType;
                    });
                  },
                  onImagesAdded: _addImages,
                  onRemoveImage: _removeImage,
                  onProcess: _processImages,
                ),
              _ImportStage.processing => _RecordImageImportProcessingStage(
                  imageCount: _imageFiles.length,
                  processedImageCount: _processedImageCount,
                  onCancel: _cancelProcessing,
                ),
              _ImportStage.review => _RecordImageImportReviewStage(
                  scannedTransactions: _scannedTransactions,
                  transactionIndexesByDay: _groupedByDay(),
                  selectedCount: _selectedCount,
                  isSaving: _isSaving,
                  transactionCategories: _transactionCategories,
                  accounts: _accounts,
                  onTransactionEdited: _updateTransaction,
                  onTypeChanged: _changeType,
                  onSelectedChanged: (index, isSelected) {
                    setState(() {
                      _scannedTransactions[index].isSelected = isSelected;
                    });
                  },
                  onAllSelectedChanged: (isSelected) {
                    setState(() {
                      for (final scannedTransaction in _scannedTransactions) {
                        scannedTransaction.isSelected = isSelected;
                      }
                    });
                  },
                  onSave: _saveSelected,
                ),
            },
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Picking widgets
// -----------------------------------------------------------------------------

/// First stage: choose the wallet type and the screenshots to read.
class _RecordImageImportPickingStage extends StatelessWidget {
  static final _log = Logger('RecordImageImport');

  final List<File> imageFiles;
  final int maxImages;
  final WalletType walletType;
  final ValueChanged<WalletType> onWalletTypeChanged;
  final ValueChanged<List<File>> onImagesAdded;
  final ValueChanged<int> onRemoveImage;
  final VoidCallback onProcess;

  const _RecordImageImportPickingStage({
    required this.imageFiles,
    required this.maxImages,
    required this.walletType,
    required this.onWalletTypeChanged,
    required this.onImagesAdded,
    required this.onRemoveImage,
    required this.onProcess,
  });

  Future<void> _addImages(BuildContext context) async {
    if (imageFiles.length >= maxImages) {
      ThemedToast.showToast(
          "You can upload up to $maxImages images at a time.");
      return;
    }

    try {
      final xFiles =
          await ImagePicker().pickMultiImage(maxWidth: 2000, imageQuality: 85);

      if (xFiles.isEmpty || !context.mounted) return;

      final remaining = maxImages - imageFiles.length;
      if (xFiles.length > remaining) {
        ThemedToast.showToast(
            "Only the first $remaining image(s) were added (limit $maxImages).");
      }

      onImagesAdded(
          xFiles.take(remaining).map((xFile) => File(xFile.path)).toList());
    } catch (e) {
      _log.severe("Failed to pick image", e);
      ThemedToast.showToast(
          "Unable to access images. Please check app permissions.");
    }
  }

  void _previewImage(BuildContext context, File imageFile) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(10),
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            InteractiveViewer(child: Center(child: Image.file(imageFile))),
            Positioned(
              top: 4,
              right: 4,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: Row(
            children: [
              Icon(Icons.info_outline, size: 18, color: colorScheme.onTertiary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  "Add screenshots of your wallet app's transaction history. The Coin Log Reader server reads the transactions from them.",
                  style: TextStyle(fontSize: 13, color: colorScheme.onTertiary),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(
            children: [
              Text("Screenshots from:  ",
                  style: Theme.of(context).textTheme.bodyMedium),
              SwitchButton(
                labels: WalletType.values
                    .map((walletType) => walletType.name)
                    .toList(),
                selectedValue: walletType.name,
                onChanged: (walletTypeName) =>
                    onWalletTypeChanged(WalletType.fromName(walletTypeName)),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          child: Text(
            "${imageFiles.length} / $maxImages images",
            style: Theme.of(context).textTheme.displaySmall,
          ),
        ),
        Expanded(
          child: imageFiles.isEmpty
              ? _RecordImageImportPickingStageEmptyImagePlaceholder(
                  onTap: () => _addImages(context))
              : GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                  ),
                  itemCount: imageFiles.length < maxImages
                      ? imageFiles.length + 1
                      : imageFiles.length,
                  itemBuilder: (context, index) {
                    if (index == imageFiles.length) {
                      return _RecordImageImportPickingStageAddImageTile(
                          onTap: () => _addImages(context));
                    }
                    return _RecordImageImportPickingStageImageThumbnail(
                      imageFile: imageFiles[index],
                      label: "${index + 1}",
                      onTap: () => _previewImage(context, imageFiles[index]),
                      onRemove: () => onRemoveImage(index),
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            height: 44,
            child: ElevatedButton.icon(
              onPressed: imageFiles.isEmpty ? null : onProcess,
              icon: const Icon(Icons.auto_awesome, size: 20),
              label: Text(imageFiles.isEmpty
                  ? "Add images to continue"
                  : "Process ${imageFiles.length} image(s)"),
            ),
          ),
        ),
      ],
    );
  }
}

class _RecordImageImportPickingStageEmptyImagePlaceholder
    extends StatelessWidget {
  final VoidCallback onTap;

  const _RecordImageImportPickingStageEmptyImagePlaceholder(
      {required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.all(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          decoration: BoxDecoration(
            color: colorScheme.tertiary.withValues(alpha: 0.4),
            border: Border.all(color: colorScheme.primary, width: 1.5),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add_photo_alternate_outlined,
                    size: 64, color: colorScheme.primary),
                const SizedBox(height: 10),
                Text("Tap to add images",
                    style: Theme.of(context).textTheme.displayMedium),
                const SizedBox(height: 4),
                Text("Choose from your gallery",
                    style:
                        TextStyle(fontSize: 13, color: colorScheme.onTertiary)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecordImageImportPickingStageAddImageTile extends StatelessWidget {
  final VoidCallback onTap;

  const _RecordImageImportPickingStageAddImageTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        decoration: BoxDecoration(
          color: colorScheme.tertiary.withValues(alpha: 0.4),
          border: Border.all(color: colorScheme.primary, width: 1.5),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_photo_alternate_outlined,
                color: colorScheme.primary),
            const SizedBox(height: 4),
            Text("Add",
                style: TextStyle(
                    fontSize: 13,
                    color: colorScheme.primary,
                    fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}

class _RecordImageImportPickingStageImageThumbnail extends StatelessWidget {
  final File imageFile;
  final String label;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _RecordImageImportPickingStageImageThumbnail({
    required this.imageFile,
    required this.label,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          onTap: onTap,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(imageFile, fit: BoxFit.cover, cacheWidth: 300),
          ),
        ),
        Positioned(
          left: 4,
          bottom: 4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
                color: Colors.black54, borderRadius: BorderRadius.circular(4)),
            child: Text(label,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold)),
          ),
        ),
        Positioned(
          top: 2,
          right: 2,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                  color: Colors.black54, shape: BoxShape.circle),
              child: const Icon(Icons.close, size: 16, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Processing widgets
// -----------------------------------------------------------------------------

/// Second stage: progress while the backend reads the images.
class _RecordImageImportProcessingStage extends StatelessWidget {
  final int imageCount;
  final int processedImageCount;
  final VoidCallback onCancel;

  const _RecordImageImportProcessingStage({
    required this.imageCount,
    required this.processedImageCount,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final currentImageNumber = (processedImageCount + 1).clamp(1, imageCount);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 48,
              height: 48,
              child: CircularProgressIndicator(
                  color: colorScheme.primary, strokeWidth: 4),
            ),
            const SizedBox(height: 20),
            Text("Reading image $currentImageNumber of $imageCount...",
                style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: imageCount == 0 ? null : processedImageCount / imageCount,
              color: colorScheme.primary,
              backgroundColor: colorScheme.tertiary,
            ),
            const SizedBox(height: 8),
            Text(
              "The first image can take longer while the server gets ready.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: colorScheme.onTertiary),
            ),
            const SizedBox(height: 20),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: colorScheme.primary,
                side: BorderSide(color: colorScheme.primary),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6)),
              ),
              onPressed: onCancel,
              child: const Text("Cancel"),
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Review widgets
// -----------------------------------------------------------------------------

/// Third stage: review, edit and select the detected transactions, then save.
class _RecordImageImportReviewStage extends StatelessWidget {
  final List<ScannedTransaction> scannedTransactions;
  final Map<DateTime, List<int>> transactionIndexesByDay;
  final int selectedCount;
  final bool isSaving;
  final List<TransactionCategory> transactionCategories;
  final List<Account> accounts;
  final void Function(int index, Record_ editedRecord) onTransactionEdited;
  final void Function(int index, String type) onTypeChanged;
  final void Function(int index, bool isSelected) onSelectedChanged;
  final ValueChanged<bool> onAllSelectedChanged;
  final VoidCallback onSave;

  const _RecordImageImportReviewStage({
    required this.scannedTransactions,
    required this.transactionIndexesByDay,
    required this.selectedCount,
    required this.isSaving,
    required this.transactionCategories,
    required this.accounts,
    required this.onTransactionEdited,
    required this.onTypeChanged,
    required this.onSelectedChanged,
    required this.onAllSelectedChanged,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isAllSelected = selectedCount == scannedTransactions.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
          color: colorScheme.tertiary,
          child: Row(
            children: [
              Checkbox(
                value:
                    isAllSelected ? true : (selectedCount == 0 ? false : null),
                tristate: true,
                activeColor: colorScheme.primary,
                onChanged: (_) => onAllSelectedChanged(!isAllSelected),
              ),
              Expanded(
                child: Text(
                  "${scannedTransactions.length} found · $selectedCount selected",
                  style: Theme.of(context).textTheme.displayMedium,
                ),
              ),
              Text("Tap to edit",
                  style:
                      TextStyle(fontSize: 12, color: colorScheme.onTertiary)),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            children: [
              for (final dayMapEntry in transactionIndexesByDay.entries)
                _RecordImageImportReviewStageScannedRecordDay(
                  dateTime: dayMapEntry.key,
                  indexes: dayMapEntry.value,
                  scannedTransactions: scannedTransactions,
                  transactionCategories: transactionCategories,
                  accounts: accounts,
                  onTransactionEdited: onTransactionEdited,
                  onTypeChanged: onTypeChanged,
                  onSelectedChanged: onSelectedChanged,
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            height: 44,
            child: ElevatedButton.icon(
              onPressed: selectedCount == 0 || isSaving ? null : onSave,
              icon: isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.check, size: 20),
              label: Text(isSaving
                  ? "Saving..."
                  : "Save $selectedCount transaction(s)"),
            ),
          ),
        ),
      ],
    );
  }
}

class _RecordImageImportReviewStageScannedRecordDay extends StatelessWidget {
  final DateTime dateTime;
  final List<int> indexes;
  final List<ScannedTransaction> scannedTransactions;
  final List<TransactionCategory> transactionCategories;
  final List<Account> accounts;
  final void Function(int index, Record_ editedRecord) onTransactionEdited;
  final void Function(int index, String type) onTypeChanged;
  final void Function(int index, bool isSelected) onSelectedChanged;

  const _RecordImageImportReviewStageScannedRecordDay({
    required this.dateTime,
    required this.indexes,
    required this.scannedTransactions,
    required this.transactionCategories,
    required this.accounts,
    required this.onTransactionEdited,
    required this.onTypeChanged,
    required this.onSelectedChanged,
  });

  TransactionCategory? _findTransactionCategory(int? transactionCategoryId) {
    if (transactionCategoryId == null) return null;
    return transactionCategories
        .where((transactionCategory) =>
            transactionCategory.identifier == transactionCategoryId)
        .firstOrNull;
  }

  Account? _findAccount(int? accountId) {
    if (accountId == null) return null;
    return accounts
        .where((account) => account.identifier == accountId)
        .firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    double sumIncome = 0;
    double sumExpense = 0;
    for (final index in indexes) {
      final scannedTransaction = scannedTransactions[index];
      if (!scannedTransaction.isSelected) continue;
      if (scannedTransaction.type == RecordType.income.name)
        sumIncome += scannedTransaction.amount;
      if (scannedTransaction.type == RecordType.expense.name)
        sumExpense += scannedTransaction.amount;
    }

    return Card(
      elevation: 1,
      color: Theme.of(context).colorScheme.secondary,
      clipBehavior: Clip.antiAliasWithSaveLayer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(7, 0, 7, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RecordDayHeader(
              date:
                  "${DateTimeFormatter.toDayMonth(dateTime)}  ${weekMap[dateTime.weekday.toString()]}",
              sumIncome: sumIncome.toStringAsFixed(2),
              sumExpense: sumExpense.toStringAsFixed(2),
            ),
            const Divider(height: 5),
            for (final index in indexes)
              _RecordImageImportReviewStageScannedRecordDayBodyItem(
                scannedTransaction: scannedTransactions[index],
                transactionCategory: _findTransactionCategory(
                    scannedTransactions[index].transactionCategoryId),
                account: _findAccount(scannedTransactions[index].accountId),
                destinationAccount: _findAccount(
                    scannedTransactions[index].destinationAccountId),
                onTransactionEdited: (editedRecord) =>
                    onTransactionEdited(index, editedRecord),
                onTypeChanged: (type) => onTypeChanged(index, type),
                onSelectedChanged: (isSelected) =>
                    onSelectedChanged(index, isSelected),
              ),
          ],
        ),
      ),
    );
  }
}

class _RecordImageImportReviewStageScannedRecordDayBodyItem
    extends StatelessWidget {
  final ScannedTransaction scannedTransaction;
  final TransactionCategory? transactionCategory;
  final Account? account;
  final Account? destinationAccount;
  final ValueChanged<Record_> onTransactionEdited;
  final ValueChanged<String> onTypeChanged;
  final ValueChanged<bool> onSelectedChanged;

  const _RecordImageImportReviewStageScannedRecordDayBodyItem({
    required this.scannedTransaction,
    required this.transactionCategory,
    required this.account,
    required this.destinationAccount,
    required this.onTransactionEdited,
    required this.onTypeChanged,
    required this.onSelectedChanged,
  });

  Future<void> _editTransaction(BuildContext context) async {
    final draftRecord = Record_(
      date: scannedTransaction.date,
      // RecordDetails needs a type: start from the direction shown in the image. The user can switch it there.
      type: scannedTransaction.type ??
          (scannedTransaction.isMoneyOut
              ? RecordType.expense.name
              : RecordType.income.name),
      amount: scannedTransaction.amount,
      description: scannedTransaction.description,
      transactionCategoryId: scannedTransaction.transactionCategoryId,
      sourceAccountId: scannedTransaction.accountId,
      destinationAccountId: scannedTransaction.destinationAccountId,
    );

    final editedRecord =
        await Navigator.of(context).push(RouterUtils.createRoute(
      RecordDetails(
          returnTo: RecordImageImport.classNameValue, draftRecord: draftRecord),
    ));

    if (editedRecord is Record_) onTransactionEdited(editedRecord);
  }

  Future<void> _selectType(BuildContext context) async {
    final colorScheme = Theme.of(context).colorScheme;

    final type = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: colorScheme.secondary,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                scannedTransaction.description ?? "Select type",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.displayMedium,
              ),
              subtitle: Text(
                "${DateTimeFormatter.toDate(scannedTransaction.date)} ${DateTimeFormatter.toTime(scannedTransaction.date)} · ${scannedTransaction.isMoneyOut ? '-' : '+'}${scannedTransaction.amount.toStringAsFixed(2)}",
                style: TextStyle(fontSize: 12, color: colorScheme.onTertiary),
              ),
            ),
            const Divider(height: 1),
            for (final recordType in [
              RecordType.expense,
              RecordType.income,
              RecordType.transfer
            ])
              ListTile(
                leading: Icon(
                  switch (recordType) {
                    RecordType.expense => Icons.remove_circle_outline,
                    RecordType.income => Icons.add_circle_outline,
                    RecordType.transfer => Icons.swap_horiz,
                  },
                  color: switch (recordType) {
                    RecordType.expense => colorScheme.danger,
                    RecordType.income => colorScheme.success,
                    RecordType.transfer => colorScheme.primary,
                  },
                ),
                title: Text(recordType.name,
                    style: Theme.of(context).textTheme.bodyMedium),
                trailing: scannedTransaction.type == recordType.name
                    ? Icon(Icons.check, color: colorScheme.primary)
                    : null,
                onTap: () => Navigator.of(context).pop(recordType.name),
              ),
          ],
        ),
      ),
    );

    if (type != null) onTypeChanged(type);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final type = scannedTransaction.type;
    final isTransfer = type == RecordType.transfer.name;
    final typeColor = switch (type) {
      null => colorScheme.onTertiary,
      _ when type == RecordType.income.name => colorScheme.success,
      _ when isTransfer => colorScheme.primary,
      _ => colorScheme.danger,
    };
    // Before a type is chosen, the sign shows the direction from the image in a neutral colour.
    // A transfer only moves money between accounts, so it has no sign.
    final amountSign = switch (type) {
      null => scannedTransaction.isMoneyOut ? '-' : '+',
      _ when type == RecordType.income.name => '+',
      _ when isTransfer => '',
      _ => '-',
    };
    final details = (scannedTransaction.description?.isNotEmpty ?? false)
        ? scannedTransaction.description!
        : "(No details)";
    final sourceLabel = scannedTransaction.sourceImageIndex != null
        ? "Image ${scannedTransaction.sourceImageIndex! + 1}"
        : null;

    return InkWell(
      onTap: () => _editTransaction(context),
      child: Opacity(
        opacity: scannedTransaction.isSelected ? 1 : 0.5,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              SizedBox(
                width: 32,
                child: Checkbox(
                  value: scannedTransaction.isSelected,
                  activeColor: colorScheme.primary,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                  onChanged: (value) => onSelectedChanged(value ?? false),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 10, 0),
                child: Stack(
                  children: [
                    Icon(
                      isTransfer
                          ? Icons.swap_horiz
                          : transactionCategory != null
                              ? getTransactionCategoryIconData(
                                  transactionCategory!.icon)
                              : Icons.help_outline,
                      color: isTransfer || transactionCategory != null
                          ? null
                          : colorScheme.onTertiary,
                    ),
                    if (account != null)
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(3)),
                          child: Icon(getAccountIconData(account!.icon),
                              color: const Color(0xffFFD700), size: 15),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(details, maxLines: 2, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text(
                      [
                        DateTimeFormatter.toTime(scannedTransaction.date),
                        if (sourceLabel != null) sourceLabel,
                        if (scannedTransaction.walletTransactionType != null)
                          scannedTransaction.walletTransactionType!,
                        if (isTransfer)
                          "${account?.name ?? '?'} → ${destinationAccount?.name ?? '?'}"
                        else if (transactionCategory != null)
                          transactionCategory!.name,
                        if (scannedTransaction.isDuplicate) "Duplicate",
                      ].join(" · "),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12, color: colorScheme.onTertiary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    "$amountSign${scannedTransaction.amount.toStringAsFixed(2)}",
                    style: TextStyle(color: typeColor),
                  ),
                  const SizedBox(height: 2),
                  _RecordImageImportReviewStageScannedRecordDayBodyItemTypeChip(
                      type: type, onTap: () => _selectType(context)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecordImageImportReviewStageScannedRecordDayBodyItemTypeChip
    extends StatelessWidget {
  final String? type;
  final VoidCallback onTap;

  const _RecordImageImportReviewStageScannedRecordDayBodyItemTypeChip(
      {required this.type, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = switch (type) {
      null => colorScheme.primary,
      _ when type == RecordType.income.name => colorScheme.success,
      _ when type == RecordType.transfer.name => colorScheme.primary,
      _ => colorScheme.danger,
    };

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          border: Border.all(color: color),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(type ?? "Select type",
                style: TextStyle(
                    fontSize: 11, color: color, fontWeight: FontWeight.bold)),
            Icon(Icons.arrow_drop_down, size: 14, color: color),
          ],
        ),
      ),
    );
  }
}
