import 'dart:typed_data';

import 'package:f2c/core/shared/utils/download/file_download_stub.dart'
    if (dart.library.html) 'package:f2c/core/shared/utils/download/file_download_web.dart'
    as impl;

/// Saves [bytes] as a file named [fileName] in the user's browser.
///
/// The app is web-only; on other platforms (e.g. unit tests on the VM) this
/// throws [UnsupportedError].
void downloadFile({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
}) =>
    impl.downloadFile(bytes: bytes, fileName: fileName, mimeType: mimeType);
