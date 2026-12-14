import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../app/copy.dart';
import '../../../widgets/meurah_mark.dart';

/// Layar muka: sapaan harian dan contoh pertanyaan.
class Welcome extends StatelessWidget {
  const Welcome({super.key, required this.sending, required this.onExample});

  final bool sending;
  final ValueChanged<String> onExample;

  static const examples = [
    'Bagaimana prosedur pengisian KRS bagi mahasiswa aktif?',
    'Apa syarat mengajukan cuti akademik?',
    'Kapan batas akhir pembayaran UKT?',
    'Apa saja syarat kelulusan dan yudisium?',
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, viewport) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 32, 20, 20),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: viewport.maxHeight - 52),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const MeurahMark(size: 28),
                  const SizedBox(height: 20),
                  Text(
                    greetingForToday(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontFamily: 'GoogleSans',
                      fontSize: 32,
                      fontWeight: FontWeight.w600,
                      height: 1.12,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Tanyakan soal KRS, UKT, cuti akademik, atau kelulusan. Meurah menjawab dari dokumen resmi Universitas Malikussaleh.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.inkSoft,
                      fontSize: 14,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final example in examples)
                        Material(
                          color: Colors.white,
                          shape: const StadiumBorder(
                            side: BorderSide(color: AppColors.line),
                          ),
                          child: InkWell(
                            customBorder: const StadiumBorder(),
                            onTap: sending ? null : () => onExample(example),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              child: Text(
                                example,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppColors.inkSoft,
                                  fontSize: 12.5,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
