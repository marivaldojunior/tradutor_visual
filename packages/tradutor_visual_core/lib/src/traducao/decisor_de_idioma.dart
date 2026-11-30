import '../escrita/seletor_de_escrita.dart';
import 'servico_de_traducao.dart';

final _letra = RegExp(r'\p{L}', unicode: true);

/// Escolhe o idioma de origem a partir dos candidatos do Language ID.
///
/// O Kotlin devolve todos os candidatos, com a confiança (limite de 0,01).
/// As regras ficam aqui, testadas sem aparelho.
///
/// **Bloco ou frame.** O Language ID erra mais em textos curtos: "Menu" é
/// inglês, francês, alemão e português ao mesmo tempo. Por isso:
/// - um bloco com [minimoDeLetras] letras ou mais usa o próprio texto;
/// - um bloco curto usa o texto do frame inteiro (todos os blocos juntos),
///   que tem mais contexto;
/// - se o frame também não decide, o bloco curto tenta o próprio texto. Um
///   nome como "Bahnhofstraße" é curto, mas claro.
///
/// O custo: num cardápio francês com uma palavra solta em inglês, a palavra
/// é traduzida como francês. Para uma cena de câmera (placa, cardápio), um
/// idioma por cena é o caso comum.
///
/// Fonte: https://developers.google.com/ml-kit/language/identification
final class DecisorDeIdioma {
  const DecisorDeIdioma({this.confiancaMinima = 0.5, this.minimoDeLetras = 20});

  /// 0,5 é o limite padrão do `identifyLanguage` do ML Kit. Abaixo dele, o
  /// primeiro candidato de um texto curto muda de um frame para outro, e a
  /// tradução mudaria junto. É melhor não traduzir do que traduzir do idioma
  /// errado: o usuário ainda vê o texto original.
  final double confiancaMinima;

  /// Só letras contam: um preço como "12,50 €" não diz nada sobre o idioma.
  /// 20 letras são 3 ou 4 palavras, o tamanho de uma linha de cardápio.
  final int minimoDeLetras;

  /// `true` se o texto é longo o bastante para o Language ID do próprio
  /// bloco.
  ///
  /// Fase 4: um caractere CJK conta como [ContagemDeEscrita.pesoCjk] letras.
  /// Sem o peso, um bloco chinês precisaria de 20 ideogramas (uma frase
  /// longa) para usar o próprio idioma, e quase todo bloco de um cardápio
  /// chinês cairia no idioma do frame inteiro.
  bool textoSuficiente(String texto) {
    final cjk = ContagemDeEscrita.de(texto).cjk;
    final letras = _letra.allMatches(texto).length;
    // O `\p{L}` já conta o CJK uma vez; o peso soma o resto.
    return letras + cjk * (ContagemDeEscrita.pesoCjk - 1) >= minimoDeLetras;
  }

  /// O código do idioma de origem, ou nulo quando não dá para decidir.
  ///
  /// Dá nulo quando:
  /// - o primeiro candidato é `und` (o ML Kit não reconheceu o idioma);
  /// - a confiança fica abaixo de [confiancaMinima];
  /// - o idioma é uma forma romanizada (`ja-Latn`, `ru-Latn`, `hi-Latn`...):
  ///   o modelo de tradução espera a escrita nativa, e "konnichiwa" iria
  ///   para o tradutor de japonês como se fosse kana;
  /// - o tradutor não aceita o idioma ([suportados]). O Language ID conhece
  ///   mais de 100 idiomas, e a tradução, mais de 50.
  String? escolher(
    List<IdiomaIdentificado> candidatos, {
    required Set<String> suportados,
  }) {
    if (candidatos.isEmpty) return null;
    final melhor = candidatos.reduce(
      (a, b) => b.confianca > a.confianca ? b : a,
    );
    if (melhor.codigo == codigoIndefinido) return null;
    if (melhor.confianca < confiancaMinima) return null;
    final partes = melhor.codigo.split('-');
    if (partes.length > 1 && partes[1] == 'Latn') return null;
    final idioma = partes.first;
    return suportados.contains(idioma) ? idioma : null;
  }
}
