import 'dart:html' as html;

Future<void> downloadInvoice({
  required String fileName,
  required String htmlDocument,
}) async {
  final blob = html.Blob([htmlDocument], 'text/html;charset=utf-8');
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)
    ..download = fileName
    ..style.display = 'none';
  html.document.body?.children.add(anchor);
  anchor.click();
  anchor.remove();
  Future<void>.delayed(Duration.zero, () => html.Url.revokeObjectUrl(url));
}
