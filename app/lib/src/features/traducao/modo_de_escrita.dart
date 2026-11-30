import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

/// A escolha do usuário para o modelo do OCR (Fase 4).
///
/// Fica fora do `autoDispose` da tela: a escolha vale até o app fechar, como
/// o idioma de destino.
class ModoDeEscritaNotifier extends Notifier<ModoDeEscrita> {
  @override
  ModoDeEscrita build() => const EscritaAutomatica();

  void escolher(ModoDeEscrita modo) => state = modo;
}

final modoDeEscritaProvider =
    NotifierProvider<ModoDeEscritaNotifier, ModoDeEscrita>(
      ModoDeEscritaNotifier.new,
    );

/// As opções do menu, na ordem.
const opcoesDeEscrita = <ModoDeEscrita>[
  EscritaAutomatica(),
  EscritaFixa(Escrita.latina),
  EscritaFixa(Escrita.chinesa),
  EscritaFixa(Escrita.japonesa),
  EscritaFixa(Escrita.coreana),
];

String nomeDoModo(ModoDeEscrita modo) => switch (modo) {
  EscritaAutomatica() => 'Automática',
  EscritaFixa(:final escrita) => escrita.nome,
};

/// Um símbolo curto da escrita para a barra do app.
String simboloDaEscrita(Escrita escrita) => switch (escrita) {
  Escrita.latina => 'Aa',
  Escrita.chinesa => '中',
  Escrita.japonesa => 'あ',
  Escrita.coreana => '한',
};
