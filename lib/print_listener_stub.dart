void registerPrintListeners({
  required void Function() onBeforePrint,
  required void Function() onAfterPrint,
  required void Function() onCtrlPrint,
  required bool Function() isCtrlPrintReady,
}) {}

void unregisterPrintListeners() {}

void printHtmlContent(String html) {}
