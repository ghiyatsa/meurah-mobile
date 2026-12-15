import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_motion.dart';
import '../../../app/app_theme.dart';
import '../../../meurah_api.dart';
import '../chat_controller.dart';
import 'composer.dart';
import 'thread_view.dart';

/// Isi layar percakapan: pesan yang bisa digulir di atas kolom tanya tetap.
///
/// Tinggi kolom tanya diukur saat layout ([_MeasureSize]) dan diteruskan ke
/// [ThreadView] sebagai padding bawah daftar, sehingga elemen terakhir
/// tidak pernah tertutup kolom input — juga saat fokus atau multiline.
class ChatBody extends StatefulWidget {
  const ChatBody({
    super.key,
    required this.chat,
    required this.scroll,
    required this.input,
    required this.focusNode,
    required this.signedIn,
    required this.showJumpToBottom,
    required this.headerBottomInset,
    required this.onJumpToBottom,
    required this.onAsk,
    required this.onRetry,
    required this.onRate,
    required this.onNotice,
    required this.onSend,
    required this.onLogin,
    this.onInputHeightChanged,
  });

  final ChatController chat;
  final ScrollController scroll;
  final TextEditingController input;
  final FocusNode focusNode;
  final bool signedIn;
  final bool showJumpToBottom;

  /// Jarak dari tepi atas layar ke tepi bawah pill header.
  final double headerBottomInset;

  final VoidCallback onJumpToBottom;
  final ValueChanged<String> onAsk;
  final ValueChanged<String> onRetry;
  final void Function(ChatMessage message, String rating) onRate;
  final ValueChanged<String> onNotice;
  final VoidCallback onSend;
  final VoidCallback onLogin;

  /// Dipanggil setiap kali tinggi kolom input berubah (fokus, baris
  /// bertambah, keyboard) agar halaman dapat menempelkan scroll ke bawah.
  final VoidCallback? onInputHeightChanged;

  @override
  State<ChatBody> createState() => _ChatBodyState();
}

class _ChatBodyState extends State<ChatBody> {
  /// Tinggi kolom tanya (termasuk ajakan masuk bila tampil) terukur.
  double _inputHeight = 0;

  /// Banner galat global ditutup pengguna untuk galat yang sedang
  /// tampil ini; direset setiap nomor urut galat controller berubah.
  bool _bannerDismissed = false;
  int _bannerSeq = 0;

  @override
  void initState() {
    super.initState();
    _bannerSeq = widget.chat.promptErrorSeq;
  }

  @override
  void didUpdateWidget(ChatBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    final seq = widget.chat.promptErrorSeq;
    if (seq != _bannerSeq) {
      _bannerSeq = seq;
      _bannerDismissed = false;
    }
  }

  void _onInputSize(Size size) {
    if (!mounted || (size.height - _inputHeight).abs() <= 0.5) return;
    setState(() => _inputHeight = size.height);
    widget.onInputHeightChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final chat = widget.chat;
    return Stack(
      children: [
        Positioned.fill(
          child: ThreadView(
            chat: chat,
            scroll: widget.scroll,
            headerBottomInset: widget.headerBottomInset,
            bottomInset: _inputHeight,
            composerFocus: widget.focusNode,
            onAsk: widget.onAsk,
            onRetry: widget.onRetry,
            onRate: widget.onRate,
            onNotice: widget.onNotice,
          ),
        ),
        // Gradasi tepi: konten memudar masuk/keluar di belakang header &
        // kolom input yang melayang, bukan terpotong keras. Atas mulai
        // dari tepi layar sampai 24dp di bawah pill; bawah tepat di atas
        // kolom input terukur.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: widget.headerBottomInset + 24,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    context.appColors.surface,
                    context.appColors.surface.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
        // Bawah berjangkar di tepi layar seperti atas: 48dp teratas
        // memudar ke opak, sisanya opak penuh di belakang composer
        // sehingga teks tidak tembus samar melalui permukaannya.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: _inputHeight + 48,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    context.appColors.surface.withValues(alpha: 0),
                    context.appColors.surface,
                    context.appColors.surface,
                  ],
                  stops: [0, 48 / (_inputHeight + 48), 1],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSwitcher(
                    duration: AppMotion.duration(context, AppMotion.micro),
                    transitionBuilder: (child, animation) =>
                        ScaleTransition(scale: animation, child: child),
                    child:
                        widget.showJumpToBottom &&
                            chat.messages.isNotEmpty &&
                            !chat.opening
                        ? Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: _JumpToBottomButton(
                              onTap: widget.onJumpToBottom,
                              key: const ValueKey('jump'),
                            ),
                          )
                        : const SizedBox.shrink(key: ValueKey('no-jump')),
                  ),
                  // Mengetik hanya membangun ulang kolom tanya, bukan seluruh
                  // halaman percakapan.
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: widget.input,
                    builder: (context, value, _) => _MeasureSize(
                      onSize: _onInputSize,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (chat.promptError != null && !_bannerDismissed)
                            _PromptErrorBanner(
                              text: chat.promptError!,
                              onDismiss: () =>
                                  setState(() => _bannerDismissed = true),
                            ),
                          // Ajakan masuk baru muncul setelah percakapan tamu ada
                          // isinya; di layar muka ia hanya menambah bising.
                          if (!widget.signedIn && chat.messages.isNotEmpty)
                            _SignInHint(onLogin: widget.onLogin),
                          Composer(
                            input: widget.input,
                            focusNode: widget.focusNode,
                            sending: chat.sending,
                            canSend: chat.canAsk(value.text),
                            onSend: widget.onSend,
                            onStop: chat.stopAnswer,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Melaporkan ukuran anaknya setiap kali layout berubah (termasuk saat
/// animasi ukuran berjalan) lewat callback, satu frame setelah layout.
class _MeasureSize extends SingleChildRenderObjectWidget {
  const _MeasureSize({required this.onSize, required super.child});

  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasureSize(onSize);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMeasureSize renderObject,
  ) {
    renderObject.onSize = onSize;
  }
}

class _RenderMeasureSize extends RenderProxyBox {
  _RenderMeasureSize(this.onSize);

  ValueChanged<Size> onSize;
  Size? _reported;

  @override
  void performLayout() {
    super.performLayout();
    if (size != _reported) {
      _reported = size;
      final snapshot = size;
      WidgetsBinding.instance.addPostFrameCallback((_) => onSize(snapshot));
    }
  }
}

/// Banner galat melayang tepat di atas kolom input: kartu dengan
/// permukaan tembus seperti pill/composer berisi detail error ramah
/// dan tombol tutup. Retry pengiriman ada di bawah bubble pengguna.
class _PromptErrorBanner extends StatelessWidget {
  const _PromptErrorBanner({required this.text, required this.onDismiss});

  final String text;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
        decoration: BoxDecoration(
          color: context.appColors.surface.withValues(alpha: 0.88),
          border: Border.all(color: context.appColors.dangerLine),
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A101828),
              blurRadius: 12,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(
              LucideIcons.cloudOff,
              size: 16,
              color: context.appColors.danger,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                friendlyErrorMessage(text),
                style: TextStyle(
                  color: context.appColors.danger,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Tutup',
              onPressed: onDismiss,
              style: IconButton.styleFrom(
                foregroundColor: context.appColors.danger,
                minimumSize: const Size.square(36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: EdgeInsets.zero,
              ),
              icon: const Icon(LucideIcons.x, size: 18),
            ),
          ],
        ),
      ),
    );
  }
}

/// Jalan pintas kembali ke jawaban terbaru saat pengguna membaca ke atas.
class _JumpToBottomButton extends StatelessWidget {
  const _JumpToBottomButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.appColors.surface,
      shape: CircleBorder(side: BorderSide(color: context.appColors.line)),
      elevation: 2,
      shadowColor: const Color(0x1A101828),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox.square(
          dimension: 44,
          child: Icon(
            LucideIcons.arrowDown,
            size: 19,
            color: context.appColors.inkSoft,
          ),
        ),
      ),
    );
  }
}

/// Ajakan masuk selama percakapan tamu belum tersimpan.
class _SignInHint extends StatelessWidget {
  const _SignInHint({required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        children: [
          Icon(LucideIcons.clock3, size: 14, color: context.appColors.inkFaint),
          Text(
            'Tanpa masuk, percakapan ini tidak disimpan.',
            style: TextStyle(
              color: context.appColors.inkFaint,
              fontSize: 11.5,
              height: 1.4,
            ),
          ),
          TextButton(
            onPressed: onLogin,
            style: TextButton.styleFrom(
              minimumSize: const Size(44, 32),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              tapTargetSize: MaterialTapTargetSize.padded,
              foregroundColor: context.appColors.accent,
              textStyle: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: const Text('Masuk'),
          ),
        ],
      ),
    );
  }
}
