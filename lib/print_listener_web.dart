import 'dart:js_interop';
import 'package:web/web.dart' as web;

void Function()? _onCtrlPrint;
bool Function()? _isCtrlPrintReady;

void registerPrintListeners({
  required void Function() onBeforePrint,
  required void Function() onAfterPrint,
  required void Function() onCtrlPrint,
  required bool Function() isCtrlPrintReady,
}) {
  _onCtrlPrint = onCtrlPrint;
  _isCtrlPrintReady = isCtrlPrintReady;

  web.document.addEventListener(
    'keydown',
    _onKeyDown.toJS,
  );
}

void _onKeyDown(web.Event event) {
  final ke = event as web.KeyboardEvent;
  if ((ke.ctrlKey || ke.metaKey) && ke.key == 'p') {
    ke.preventDefault();
    if (_isCtrlPrintReady != null && _isCtrlPrintReady!()) {
      _onCtrlPrint?.call();
    }
  }
}

void unregisterPrintListeners() {
  web.document.removeEventListener('keydown', _onKeyDown.toJS);
  _onCtrlPrint = null;
  _isCtrlPrintReady = null;
}

void printHtmlContent(String html) {
  final printWindow = web.window.open('', '_blank');
  if (printWindow != null) {
    printWindow.document.write(html.toJS);
    printWindow.document.close();
    printWindow.print();
  }
}
