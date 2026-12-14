import 'package:flutter_test/flutter_test.dart';
import 'package:meurah_mobile/features/chat/keyboard_focus.dart';

void main() {
  group('shouldUnfocus', () {
    test('keyboard baru dibuka tidak boleh unfocus (transisi 0 -> 1)', () {
      expect(
        shouldUnfocus(wasVisible: false, nowVisible: true, hasFocus: true),
        isFalse,
      );
    });

    test('keyboard yang sudah terlihat tidak mencabut fokus saat tetap terbuka',
        () {
      expect(
        shouldUnfocus(wasVisible: true, nowVisible: true, hasFocus: true),
        isFalse,
      );
    });

    test('transisi terlihat -> tidak terlihat mencabut fokus', () {
      expect(
        shouldUnfocus(wasVisible: true, nowVisible: false, hasFocus: true),
        isTrue,
      );
    });

    test('tanpa status sebelumnya terlihat, inset 0 tidak mencabut fokus', () {
      expect(
        shouldUnfocus(wasVisible: false, nowVisible: false, hasFocus: true),
        isFalse,
      );
    });

    test('tidak mencabut fokus bila kolom sudah tidak fokus', () {
      expect(
        shouldUnfocus(wasVisible: true, nowVisible: false, hasFocus: false),
        isFalse,
      );
    });
  });
}
