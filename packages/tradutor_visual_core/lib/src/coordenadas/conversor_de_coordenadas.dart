import 'dart:math' as math;

import '../texto/bloco_de_texto.dart';

/// Converte retângulos da imagem analisada para a tela onde o preview aparece.
///
/// O preview usa o modo `FILL_CENTER` do `PreviewView`: a imagem cresce até
/// cobrir a tela inteira, mantém a proporção e fica centralizada. A parte que
/// sobra (em cima e embaixo, ou dos lados) fica fora da tela.
///
/// ```text
///  imagem 480x640 (em pé)        tela 400x900
///  escala = max(400/480, 900/640) = 1,40625
///  imagem na tela = 675x900  →  sobram 275 px na largura
///  deslocamento X = (400 - 675) / 2 = -137,5  (as bordas laterais somem)
/// ```
///
/// Pré-requisito: o preview e a imagem analisada mostram o mesmo campo de
/// visão (mesma proporção). O `CameraController` do Kotlin configura os 2 em
/// 4:3 por esse motivo.
///
/// [espelhar] inverte o eixo X para a câmera frontal: o `PreviewView` mostra a
/// câmera frontal espelhada (como um espelho), mas as caixas do ML Kit não
/// são espelhadas.
final class ConversorDeCoordenadas {
  const ConversorDeCoordenadas({
    required this.larguraImagem,
    required this.alturaImagem,
    required this.larguraTela,
    required this.alturaTela,
    this.espelhar = false,
  });

  final double larguraImagem;
  final double alturaImagem;
  final double larguraTela;
  final double alturaTela;
  final bool espelhar;

  /// `FILL_CENTER` usa a maior escala: a imagem sempre cobre a tela.
  double get escala =>
      math.max(larguraTela / larguraImagem, alturaTela / alturaImagem);

  double get deslocamentoX => (larguraTela - larguraImagem * escala) / 2;

  double get deslocamentoY => (alturaTela - alturaImagem * escala) / 2;

  Retangulo paraTela(Retangulo naImagem) {
    final largura = naImagem.largura * escala;
    final altura = naImagem.altura * escala;
    var esquerda = naImagem.esquerda * escala + deslocamentoX;
    final topo = naImagem.topo * escala + deslocamentoY;
    if (espelhar) esquerda = larguraTela - esquerda - largura;
    return Retangulo(esquerda, topo, largura, altura);
  }
}
