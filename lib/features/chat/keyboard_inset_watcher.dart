import 'package:flutter/material.dart';

import 'keyboard_focus.dart';

/// Mencabut fokus kolom tanya hanya saat keyboard benar-benar menutup.
///
/// `didChangeMetrics` juga datang saat inset belum > 0 pada frame awal
/// animasi keyboard; membandingkan keadaan sesaat membuat fokus dicabut
/// tepat saat keyboard dibuka. Karena itu status "pernah terlihat" disimpan.
mixin KeyboardInsetWatcher<T extends StatefulWidget>
    on State<T>, WidgetsBindingObserver {
  /// Kolom tanya yang fokusnya dicabut saat keyboard menutup.
  FocusNode get keyboardFocusNode;

  bool _keyboardWasVisible = false;

  @override
  void didChangeMetrics() {
    if (!mounted) return;
    final nowVisible = View.of(context).viewInsets.bottom > 0;
    if (shouldUnfocus(
      wasVisible: _keyboardWasVisible,
      nowVisible: nowVisible,
      hasFocus: keyboardFocusNode.hasFocus,
    )) {
      keyboardFocusNode.unfocus();
    }
    _keyboardWasVisible = nowVisible;
  }

  /// Fokus dilepas: siklus berikutnya mulai dari "belum terlihat".
  void resetKeyboardVisibility() => _keyboardWasVisible = false;
}
