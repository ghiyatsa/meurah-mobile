/// Transisi inset keyboard menentukan kapan fokus dicabut.
///
/// Hanya transisi terlihat -> tidak terlihat, saat kolom masih fokus, yang
/// mencabut fokus. Inset 0 yang terbaca sesaat setelah keyboard dibuka
/// (frame awal animasi atau inset lain berubah) bukan alasan mencabut.
bool shouldUnfocus({
  required bool wasVisible,
  required bool nowVisible,
  required bool hasFocus,
}) => wasVisible && !nowVisible && hasFocus;
