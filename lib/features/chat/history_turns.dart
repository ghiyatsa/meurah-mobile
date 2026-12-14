import '../../meurah_api.dart';

/// Pasangan tanya-jawab untuk konteks server, dipotong agar permintaan
/// tetap ringan: tiga giliran terakhir, tiap isi dibatasi panjangnya.
List<HistoryTurn> historyTurnsFrom(List<ChatMessage> previousMessages) {
  final turns = <HistoryTurn>[];
  for (var index = 0; index + 1 < previousMessages.length; index++) {
    final user = previousMessages[index];
    final assistant = previousMessages[index + 1];
    if (user.isUser && !assistant.isUser) {
      turns.add(
        HistoryTurn(
          user.content.length > 500
              ? user.content.substring(0, 500)
              : user.content,
          assistant.content.length > 2000
              ? assistant.content.substring(0, 2000)
              : assistant.content,
        ),
      );
      index++;
    }
  }
  return turns.length > 3 ? turns.sublist(turns.length - 3) : turns;
}

/// Pertanyaan pengguna terakhir di antara pesan sebelumnya, untuk konteks
/// lanjutan.
String? previousQuestionFrom(List<ChatMessage> previousMessages) {
  for (final message in previousMessages.reversed) {
    if (message.isUser) return message.content;
  }
  return null;
}
