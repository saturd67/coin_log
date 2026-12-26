import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:coin_log/dto/ScannedTransaction.dart';
import 'package:coin_log/dto/BackendConnection.dart';
import 'package:coin_log/services/BackendConnectionService.dart';
import 'package:coin_log/services/BackendHttpClientService.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:logging/logging.dart';

/// The wallet app a transaction history screenshot comes from. The backend has
/// a separate reader for each, matching its WalletType.
enum WalletType {
  tngEWallet(name: "TNG eWallet", apiValue: "tng-ewallet"),
  grabPayWallet(name: "GrabPay", apiValue: "grab-pay-wallet");

  final String name;
  final String apiValue;

  const WalletType({required this.name, required this.apiValue});

  static WalletType fromName(String name) => values.firstWhere((walletType) => walletType.name == name, orElse: () => tngEWallet);
}

enum ImageTransactionErrorType {
  /// The API key was rejected (401).
  unauthorized,

  /// The server could not be reached, or did not answer in time.
  unreachable,

  /// The server could not read this image. Other images may still work.
  imageRejected,

  /// Any other failure that is not specific to one image.
  failed,
}

class ImageTransactionException implements Exception {
  final ImageTransactionErrorType errorType;
  final String message;

  const ImageTransactionException(this.errorType, this.message);

  /// Only this image failed: the remaining images can still be sent.
  bool get isImageError => errorType == ImageTransactionErrorType.imageRejected;

  @override
  String toString() => "ImageTransactionException(${errorType.name}): $message";
}

/// Sends transaction history screenshots to the backend and returns the
/// transactions it read from them.
class ImageTransactionService {
  /// Reading an image is slow, and the first request after the server starts also loads the OCR models.
  static const Duration _requestTimeout = Duration(seconds: 120);

  final _log = Logger('ImageTransactionService');

  /// Sends [imageFile] to POST /api/transaction/{wallet}/extract-image and
  /// returns the transactions found in it, each tagged with [imageIndex].
  ///
  /// Throws [ImageTransactionException]; check [ImageTransactionException.isImageError]
  /// to tell a problem with this image from one that affects every image.
  Future<List<ScannedTransaction>> extractTransactions(BackendConnection backendConnection, WalletType walletType, File imageFile, int imageIndex) async {
    final extractImageUri = BackendConnectionService.apiUri(backendConnection.serverUrl, "/transaction/${walletType.apiValue}/extract-image");
    if (extractImageUri == null) {
      throw const ImageTransactionException(ImageTransactionErrorType.failed, "The server address is not valid.");
    }
    final serverAddress = "${extractImageUri.host}:${extractImageUri.port}";

    final http.MultipartFile multipartFile;
    try {
      // The backend rejects uploads whose content type is not image/* (415).
      multipartFile = await http.MultipartFile.fromPath("upload_file", imageFile.path, contentType: _imageMediaType(imageFile.path));
    } on FileSystemException catch (e) {
      _log.warning("Failed to read image ${imageFile.path}", e);
      throw const ImageTransactionException(ImageTransactionErrorType.imageRejected, "The image file could not be opened.");
    }

    final multipartRequest = http.MultipartRequest("POST", extractImageUri)
      ..headers["X-API-Key"] = backendConnection.apiKey
      ..files.add(multipartFile);

    final http.Response response;
    http.Client? httpClient;
    try {
      final backendHttpClient = httpClient = await BackendHttpClientService().create();
      response = await () async {
        final streamedResponse = await backendHttpClient.send(multipartRequest);
        return http.Response.fromStream(streamedResponse);
      }()
          .timeout(_requestTimeout);
    } on TimeoutException {
      throw ImageTransactionException(ImageTransactionErrorType.unreachable, "The server at $serverAddress did not answer within ${_requestTimeout.inSeconds} seconds.");
    } on TlsException catch (e) {
      _log.warning("Failed to send image $imageIndex to $extractImageUri", e);
      throw ImageTransactionException(ImageTransactionErrorType.failed, "Could not make a secure connection to $serverAddress. Check that the server uses HTTPS, and that its certificate is the one included in the app.");
    } on Exception catch (e) {
      // SocketException and http.ClientException: no connection at all.
      _log.warning("Failed to send image $imageIndex to $extractImageUri", e);
      throw ImageTransactionException(ImageTransactionErrorType.unreachable, "Could not connect to $serverAddress. Check that the server is running and on the same Wi-Fi.");
    } finally {
      httpClient?.close();
    }

    _log.info("Image $imageIndex sent to $extractImageUri: HTTP ${response.statusCode}");
    final responseJson = _tryDecodeJson(response.body);
    final detail = responseJson?["detail"] is String ? responseJson!["detail"] as String : null;

    switch (response.statusCode) {
      case 200:
        try {
          final transactionJsons = responseJson!["transactions"] as List<dynamic>;
          return transactionJsons.map((transactionJson) => ScannedTransaction.fromJson(transactionJson as Map<String, dynamic>, imageIndex)).toList();
        } catch (e) {
          _log.severe("Unexpected response for image $imageIndex: ${response.body}", e);
          throw const ImageTransactionException(ImageTransactionErrorType.imageRejected, "The server's answer could not be read.");
        }
      case 401:
        throw const ImageTransactionException(ImageTransactionErrorType.unauthorized, "The server rejected the API key.");
      case 404:
        throw ImageTransactionException(ImageTransactionErrorType.failed, "$serverAddress cannot read ${walletType.name} screenshots (HTTP 404). Check the server address, or update the server.");
      case 400 || 413 || 415 || 422:
        throw ImageTransactionException(ImageTransactionErrorType.imageRejected, detail ?? "The server could not read this image (HTTP ${response.statusCode}).");
      case >= 500:
        throw ImageTransactionException(ImageTransactionErrorType.imageRejected, "The server failed while reading this image (HTTP ${response.statusCode}).");
      default:
        throw ImageTransactionException(ImageTransactionErrorType.failed, "The server answered with HTTP ${response.statusCode}${detail != null ? ": $detail" : "."}");
    }
  }

  static MediaType _imageMediaType(String path) {
    final extension = path.split(".").last.toLowerCase();
    return switch (extension) {
      "png" => MediaType("image", "png"),
      "webp" => MediaType("image", "webp"),
      "heic" || "heif" => MediaType("image", extension),
      _ => MediaType("image", "jpeg"),
    };
  }

  Map<String, dynamic>? _tryDecodeJson(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }
}
