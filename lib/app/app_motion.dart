import 'package:flutter/material.dart';

/// Token gerak bersama: satu bahasa animasi untuk seluruh aplikasi.
///
/// Durasi:
/// - [micro] 160 ms — perubahan kecil (ikon, indikator, tombol melayang).
/// - [small] 220 ms — morph kecil (composer, kontainer kecil).
/// - [medium] 300 ms — transisi halaman dan pergantian layar penuh.
///
/// Kurva: [enter] untuk elemen yang masuk, [exit] untuk yang keluar,
/// [emphasized] (Material 3) khusus transisi halaman.
abstract final class AppMotion {
  static const Duration micro = Duration(milliseconds: 160);
  static const Duration small = Duration(milliseconds: 220);
  static const Duration medium = Duration(milliseconds: 300);

  /// Durasi animasi masuk ala rise-in web.
  static const Duration riseDuration = Duration(milliseconds: 260);

  static const Curve enter = Curves.easeOutCubic;
  static const Curve exit = Curves.easeInQuad;

  /// Kurva emphasized-decelerate Material 3 untuk transisi halaman:
  /// masuk cepat di awal lalu melambat halus ke tujuan.
  static const Curve emphasized = Cubic(0.05, 0.7, 0.1, 1.0);

  /// Kurva rise-in web untuk animasi masuk elemen.
  static const Curve riseIn = Cubic(0.16, 1.0, 0.3, 1.0);

  /// Durasi yang menghormati pengaturan reduced-motion sistem:
  /// animasi dimatikan berarti durasi nol (langsung selesai).
  static Duration duration(BuildContext context, Duration token) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : token;
}
