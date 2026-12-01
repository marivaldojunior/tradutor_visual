/// O tipo da rede ativa do aparelho, como o Android informa.
enum TipoDeRede { wifi, dadosMoveis, outra, nenhuma }

/// Os fatos do aparelho que a regra de download usa. O Kotlin entrega os
/// números crus; a decisão fica no Dart ([RegraDeModelos]).
final class EstadoDoAparelho {
  const EstadoDoAparelho({required this.rede, required this.espacoLivreBytes});

  final TipoDeRede rede;
  final int espacoLivreBytes;
}

/// Os fatos do aparelho, atrás de uma interface para os testes.
abstract interface class InformacoesDoAparelho {
  Future<EstadoDoAparelho> estado();
}

/// Implementação em memória para testes.
final class InformacoesDoAparelhoFake implements InformacoesDoAparelho {
  InformacoesDoAparelhoFake({
    this.rede = TipoDeRede.wifi,
    this.espacoLivreBytes = 8 * _gb,
  });

  static const _gb = 1024 * 1024 * 1024;

  TipoDeRede rede;
  int espacoLivreBytes;

  @override
  Future<EstadoDoAparelho> estado() async =>
      EstadoDoAparelho(rede: rede, espacoLivreBytes: espacoLivreBytes);
}

/// A decisão antes de baixar um modelo.
sealed class DecisaoDeDownload {
  const DecisaoDeDownload();
}

final class PodeBaixar extends DecisaoDeDownload {
  const PodeBaixar();
}

/// O aparelho está nos dados móveis, e o usuário não liberou o uso deles.
final class PrecisaDeWifi extends DecisaoDeDownload {
  const PrecisaDeWifi();
}

final class SemRede extends DecisaoDeDownload {
  const SemRede();
}

final class SemEspaco extends DecisaoDeDownload {
  const SemEspaco({required this.necessarioBytes, required this.livreBytes});

  final int necessarioBytes;
  final int livreBytes;
}

/// A decisão antes de apagar um modelo.
sealed class DecisaoDeApagar {
  const DecisaoDeApagar();
}

final class PodeApagar extends DecisaoDeApagar {
  const PodeApagar();
}

/// Apagar funciona, mas a tela pede confirmação com o [aviso].
final class ApagarComAviso extends DecisaoDeApagar {
  const ApagarComAviso(this.aviso);

  final String aviso;
}

final class NaoPodeApagar extends DecisaoDeApagar {
  const NaoPodeApagar(this.motivo);

  final String motivo;
}

/// As regras da tela de modelos de tradução (Fase 5).
///
/// Dart puro e sem estado: o Kotlin informa a rede e o espaço livre, e esta
/// classe decide. Os testes cobrem cada caso sem aparelho.
final class RegraDeModelos {
  const RegraDeModelos({
    this.tamanhoEstimadoBytes = 30 * _mb,
    this.reservaBytes = 200 * _mb,
  });

  static const _mb = 1024 * 1024;

  /// O ML Kit diz que cada modelo de tradução tem cerca de 30 MB
  /// (developers.google.com/ml-kit/language/translation). O ML Kit não
  /// informa o tamanho exato antes do download, então a regra usa a
  /// estimativa.
  final int tamanhoEstimadoBytes;

  /// O espaço que precisa sobrar depois do download.
  ///
  /// Decisão: o app não usa o último espaço livre do aparelho. Com pouco
  /// espaço, o Android começa a falhar em outras gravações (fotos, banco de
  /// outros apps), e o download do ML Kit pode falhar no meio, depois de
  /// gastar os dados. 200 MB é uma margem para estudo; um produto mediria
  /// com dados reais.
  final int reservaBytes;

  /// O inglês vem dentro do ML Kit e não pode ser apagado: o ML Kit usa o
  /// inglês como idioma "ponte" nas traduções entre 2 idiomas que não são o
  /// inglês.
  static const idiomaEmbutido = 'en';

  DecisaoDeDownload podeBaixar(
    EstadoDoAparelho aparelho, {
    required bool permitirDadosMoveis,
  }) {
    switch (aparelho.rede) {
      case TipoDeRede.nenhuma:
        return const SemRede();
      case TipoDeRede.dadosMoveis when !permitirDadosMoveis:
        return const PrecisaDeWifi();
      case TipoDeRede.wifi || TipoDeRede.dadosMoveis || TipoDeRede.outra:
        break;
    }
    final necessario = tamanhoEstimadoBytes + reservaBytes;
    if (aparelho.espacoLivreBytes < necessario) {
      return SemEspaco(
        necessarioBytes: necessario,
        livreBytes: aparelho.espacoLivreBytes,
      );
    }
    return const PodeBaixar();
  }

  /// [idiomaDeDestino] é o idioma de destino escolhido no tradutor. Apagar
  /// o modelo dele funciona, mas a próxima tradução vai pedir o download de
  /// novo; por isso, a tela avisa.
  DecisaoDeApagar podeApagar(String idioma, {required String idiomaDeDestino}) {
    if (idioma == idiomaEmbutido) {
      return const NaoPodeApagar(
        'O inglês vem com o app e é usado em todas as traduções.',
      );
    }
    if (idioma == idiomaDeDestino) {
      return const ApagarComAviso(
        'Este é o idioma de destino. A próxima tradução vai pedir o download '
        'de novo.',
      );
    }
    return const PodeApagar();
  }
}

/// Um idioma na tela de modelos.
final class ModeloDeIdioma {
  const ModeloDeIdioma({required this.codigo, required this.baixado});

  final String codigo;
  final bool baixado;

  @override
  bool operator ==(Object other) =>
      other is ModeloDeIdioma &&
      other.codigo == codigo &&
      other.baixado == baixado;

  @override
  int get hashCode => Object.hash(codigo, baixado);

  @override
  String toString() => 'ModeloDeIdioma($codigo, baixado: $baixado)';
}

/// A lista da tela: os idiomas da [vitrine] e os baixados fora dela.
///
/// Os baixados vêm primeiro, porque são os que ocupam espaço. Um modelo
/// baixado que não está na vitrine (baixado por outra versão do app, por
/// exemplo) também aparece: sem isso, ele ocuparia espaço sem um jeito de
/// apagar.
List<ModeloDeIdioma> listarModelos({
  required Iterable<String> vitrine,
  required Set<String> baixados,
}) {
  final codigos = {...vitrine, ...baixados};
  final lista = [
    for (final codigo in codigos)
      ModeloDeIdioma(codigo: codigo, baixado: baixados.contains(codigo)),
  ];
  final ordemDaVitrine = vitrine.toList();
  int posicao(String codigo) {
    final i = ordemDaVitrine.indexOf(codigo);
    return i < 0 ? ordemDaVitrine.length : i;
  }

  lista.sort((a, b) {
    if (a.baixado != b.baixado) return a.baixado ? -1 : 1;
    final porPosicao = posicao(a.codigo).compareTo(posicao(b.codigo));
    return porPosicao != 0 ? porPosicao : a.codigo.compareTo(b.codigo);
  });
  return lista;
}

/// `1,5 GB`, `230 MB`: o espaço para a tela, com a vírgula do português.
String formatarBytes(int bytes) {
  const mb = 1024 * 1024;
  const gb = 1024 * mb;
  if (bytes >= gb) {
    return '${(bytes / gb).toStringAsFixed(1).replaceAll('.', ',')} GB';
  }
  return '${(bytes / mb).round()} MB';
}
