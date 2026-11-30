import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Idiomas que o seletor oferece como destino, com o nome em português.
///
/// É uma lista curta, e não os mais de 50 idiomas do ML Kit: cada destino
/// novo custa um download de cerca de 30 MB. A tela de modelos da Fase 5
/// pode abrir a lista inteira.
const idiomasDeDestino = <String, String>{
  'pt': 'Português',
  'en': 'Inglês',
  'es': 'Espanhol',
  'fr': 'Francês',
  'de': 'Alemão',
  'it': 'Italiano',
  'ja': 'Japonês',
  'zh': 'Chinês',
  'ko': 'Coreano',
};

/// Nome do idioma para a UI, ou o código em maiúsculas se ele não está na
/// lista (o Language ID conhece mais idiomas que o seletor).
String nomeDoIdioma(String codigo) =>
    idiomasDeDestino[codigo] ?? codigo.toUpperCase();

/// O idioma de destino escolhido. Começa no português.
class IdiomaDeDestinoNotifier extends Notifier<String> {
  @override
  String build() => 'pt';

  void escolher(String codigo) => state = codigo;
}

/// Sem `autoDispose`: a escolha continua ao sair da tela e voltar.
final idiomaDeDestinoProvider =
    NotifierProvider<IdiomaDeDestinoNotifier, String>(
      IdiomaDeDestinoNotifier.new,
    );
