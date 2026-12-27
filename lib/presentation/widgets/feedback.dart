import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

extension MessageFeedback on ScaffoldMessengerState {
  void showMessage(String message, {SnackBarAction? action}) {
    hideCurrentSnackBar();
    showSnackBar(
      SnackBar(
        content: Text(message),
        action: action,
        // Com ação, o padrão é ficar na tela até ser fechado.
        persist: false,
      ),
    );
  }
}

/// Executa uma gravação e avisa se ela falhar. Devolve se deu certo.
Future<bool> saveOrWarn(
  ScaffoldMessengerState messenger,
  Future<void> Function() action,
) async {
  try {
    await action();
    return true;
  } on Object catch (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'to_do_list',
        context: ErrorDescription('ao gravar no aparelho'),
      ),
    );
    messenger.showMessage('Não foi possível gravar no aparelho.');
    return false;
  }
}
