import 'dart:async';

/// Código que o Language ID do ML Kit devolve quando não reconhece o idioma.
const codigoIndefinido = 'und';

/// Um idioma provável de um texto, com a confiança (0 a 1).
final class IdiomaIdentificado {
  const IdiomaIdentificado(this.codigo, this.confianca);

  /// Código BCP-47, por exemplo `en`, `ja-Latn` ou [codigoIndefinido].
  final String codigo;
  final double confianca;

  @override
  bool operator ==(Object other) =>
      other is IdiomaIdentificado &&
      other.codigo == codigo &&
      other.confianca == confianca;

  @override
  int get hashCode => Object.hash(codigo, confianca);

  @override
  String toString() => 'IdiomaIdentificado($codigo, $confianca)';
}

/// Language ID e tradução no aparelho (ML Kit, no plugin nativo).
///
/// A interface só traz dados crus: todos os candidatos de idioma, sem limite
/// de confiança, e a tradução de um texto. As regras ficam no `_core`
/// (`DecisorDeIdioma`, `CacheDeTraducoes`, `FilaDeTarefas` e
/// `TradutorAoVivo`).
abstract interface class ServicoDeTraducao {
  /// Todos os idiomas prováveis do [texto], com a confiança.
  Future<List<IdiomaIdentificado>> identificarIdiomas(String texto);

  /// Códigos BCP-47 que o tradutor aceita.
  Future<Set<String>> idiomasDeTraducao();

  /// `true` se o modelo do [idioma] está no aparelho.
  Future<bool> modeloBaixado(String idioma);

  /// Baixa os modelos do par que faltam. Sem [permitirDadosMoveis], o
  /// download só acontece em Wi-Fi.
  Future<void> baixarModelos(
    String origem,
    String destino, {
    required bool permitirDadosMoveis,
  });

  /// Traduz o [texto]. Falha se um modelo do par não está no aparelho.
  Future<String> traduzir(
    String texto, {
    required String origem,
    required String destino,
  });

  /// Fase 5: os códigos dos modelos de tradução que estão no aparelho.
  Future<Set<String>> modelosBaixados();

  /// Fase 5: baixa o modelo de 1 idioma. Sem [permitirDadosMoveis], o ML Kit
  /// só baixa em Wi-Fi. A tela confere a `RegraDeModelos` antes.
  Future<void> baixarModelo(String idioma, {required bool permitirDadosMoveis});

  /// Fase 5: apaga o modelo de 1 idioma do aparelho.
  Future<void> apagarModelo(String idioma);
}

/// Um pedido de download que o [ServicoDeTraducaoFake] recebeu.
typedef PedidoDeDownload = ({
  String origem,
  String destino,
  bool permitirDadosMoveis,
});

/// Implementação em memória para testes.
///
/// Com [segurarTraducoes], cada tradução espera o [liberarTraducoes]. Assim
/// os testes conferem a fila com chamadas em andamento.
final class ServicoDeTraducaoFake implements ServicoDeTraducao {
  ServicoDeTraducaoFake({
    List<IdiomaIdentificado> Function(String texto)? identificar,
    Set<String>? suportados,
    Set<String>? baixados,
    String Function(String texto, String origem, String destino)? traduzirCom,
  }) : identificar = identificar ?? _indefinido,
       suportados = suportados ?? {'pt', 'en', 'es', 'fr', 'de', 'it', 'ja'},
       baixados = baixados ?? {'pt', 'en', 'es', 'fr', 'de', 'it', 'ja'},
       traduzirCom = traduzirCom ?? _traducaoPadrao;

  List<IdiomaIdentificado> Function(String texto) identificar;
  Set<String> suportados;
  Set<String> baixados;
  String Function(String texto, String origem, String destino) traduzirCom;

  /// Erro do próximo download, ou nulo para dar certo.
  Object? erroNoDownload;

  /// Erro de todas as traduções, ou nulo para dar certo.
  Object? erroNaTraducao;

  bool segurarTraducoes = false;

  final textosIdentificados = <String>[];
  final textosTraduzidos = <String>[];
  final downloads = <PedidoDeDownload>[];

  int emAndamento = 0;
  int maximoEmAndamento = 0;
  final _esperando = <Completer<void>>[];

  /// Solta as traduções presas por [segurarTraducoes].
  void liberarTraducoes() {
    for (final c in _esperando) {
      c.complete();
    }
    _esperando.clear();
  }

  static List<IdiomaIdentificado> _indefinido(String _) => const [
    IdiomaIdentificado(codigoIndefinido, 1),
  ];

  static String _traducaoPadrao(String texto, String origem, String destino) =>
      '[$origem→$destino] $texto';

  @override
  Future<List<IdiomaIdentificado>> identificarIdiomas(String texto) async {
    textosIdentificados.add(texto);
    return identificar(texto);
  }

  @override
  Future<Set<String>> idiomasDeTraducao() async => suportados;

  @override
  Future<bool> modeloBaixado(String idioma) async => baixados.contains(idioma);

  /// Os idiomas apagados pela tela de modelos, na ordem.
  final apagados = <String>[];

  @override
  Future<Set<String>> modelosBaixados() async => {...baixados};

  @override
  Future<void> baixarModelo(
    String idioma, {
    required bool permitirDadosMoveis,
  }) async {
    downloads.add((
      origem: idioma,
      destino: idioma,
      permitirDadosMoveis: permitirDadosMoveis,
    ));
    final erro = erroNoDownload;
    if (erro != null) {
      erroNoDownload = null;
      throw erro;
    }
    baixados.add(idioma);
  }

  @override
  Future<void> apagarModelo(String idioma) async {
    apagados.add(idioma);
    baixados.remove(idioma);
  }

  @override
  Future<void> baixarModelos(
    String origem,
    String destino, {
    required bool permitirDadosMoveis,
  }) async {
    downloads.add((
      origem: origem,
      destino: destino,
      permitirDadosMoveis: permitirDadosMoveis,
    ));
    final erro = erroNoDownload;
    if (erro != null) {
      erroNoDownload = null;
      throw erro;
    }
    baixados.addAll({origem, destino});
  }

  @override
  Future<String> traduzir(
    String texto, {
    required String origem,
    required String destino,
  }) async {
    textosTraduzidos.add(texto);
    emAndamento++;
    if (emAndamento > maximoEmAndamento) maximoEmAndamento = emAndamento;
    try {
      if (segurarTraducoes) {
        final c = Completer<void>();
        _esperando.add(c);
        await c.future;
      }
      final erro = erroNaTraducao;
      if (erro != null) throw erro;
      if (!baixados.contains(origem) || !baixados.contains(destino)) {
        throw StateError('modelo ausente: $origem → $destino');
      }
      return traduzirCom(texto, origem, destino);
    } finally {
      emAndamento--;
    }
  }
}
