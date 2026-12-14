/// Sapaan layar muka, berganti tiap hari (7 variasi, indeks dari tanggal).
/// Sama dengan daftar web agar kedua aplikasi tidak berbeda gaya.
const greetings = [
  'Mau telusuri apa hari ini?',
  'Ada yang ingin ditanyakan soal akademik?',
  'Butuh info KRS, UKT, atau cuti?',
  'Apa yang ingin kamu cari di dokumen akademik?',
  'Hari ini mau tanya soal apa?',
  'Silakan tanya soal jadwal kuliah, SKS, atau kelulusan.',
  'Mau cek aturan akademik yang mana?',
];

String greetingForToday() {
  final days = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 86400000;
  return greetings[days % greetings.length];
}
