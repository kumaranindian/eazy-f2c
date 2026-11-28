import 'dart:typed_data';

void downloadFile({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
}) {
  throw UnsupportedError('File download is only available on the web.');
}
