import 'dart:math' as math;

import '../texto/fonte_de_frames.dart';
import 'geometria.dart';
import 'modo_de_escala.dart';
import 'rotacao_da_imagem.dart';

/// Leva pontos e retângulos da imagem analisada até a tela do preview.
///
/// A conta repete, na mesma ordem, o que o `PreviewView` faz com o preview:
///
/// ```text
///  1. bruto  → em pé : gira o buffer pela rotação do frame (sentido horário)
///  2. em pé  → espelho: inverte o eixo X da imagem em pé (só na frontal)
///  3. espelho → tela  : escala e centraliza (FILL_CENTER ou FIT_CENTER)
/// ```
///
/// Armadilha do espelho: ele vem **depois** da rotação. O `PreviewView`
/// espelha a imagem já girada, na horizontal da tela. Se você espelhar o X do
/// buffer bruto (antes de girar), em 90° e 270° o espelho cai no eixo
/// vertical da tela, e as caixas ficam de cabeça para baixo.
///
/// Exemplo (FILL_CENTER, traseira em pé):
///
/// ```text
///  buffer 640x480, rotação 90 → em pé 480x640       tela 400x900
///  escala = max(400/480, 900/640) = 1,40625
///  imagem na tela = 675x900  →  sobram 275 px na largura
///  deslocamento X = (400 - 675) / 2 = -137,5  (as bordas laterais somem)
/// ```
///
/// Pré-requisito: o preview e a imagem analisada mostram o mesmo campo de
/// visão (mesma proporção). O `CameraController` do Kotlin configura os 2 em
/// 4:3 por esse motivo. A decisão de fazer a conta aqui, no Dart puro, está no
/// `docs/adr/0002`.
final class ConversorDeCoordenadas {
  const ConversorDeCoordenadas({
    required this.larguraBruta,
    required this.alturaBruta,
    required this.larguraTela,
    required this.alturaTela,
    this.rotacao = RotacaoDaImagem.graus0,
    this.espelhar = false,
    this.modo = ModoDeEscala.preencherCentro,
  });

  /// Conversor para um frame do OCR. O espelho vem da lente **do frame**, e
  /// não da lente escolhida na tela: na troca de lente, os frames atrasados
  /// da lente antiga ainda chegam.
  factory ConversorDeCoordenadas.paraFrame(
    FrameDeTexto frame, {
    required double larguraTela,
    required double alturaTela,
    ModoDeEscala modo = ModoDeEscala.preencherCentro,
  }) => ConversorDeCoordenadas(
    larguraBruta: frame.larguraBruta,
    alturaBruta: frame.alturaBruta,
    larguraTela: larguraTela,
    alturaTela: alturaTela,
    rotacao: frame.rotacao,
    espelhar: frame.lente.espelhaPreview,
    modo: modo,
  );

  /// Tamanho do buffer como o sensor entrega (`ImageProxy.width/height`).
  final double larguraBruta;
  final double alturaBruta;

  /// Tamanho do widget do preview. Qualquer unidade serve (dp ou px), desde
  /// que o desenho use a mesma.
  final double larguraTela;
  final double alturaTela;

  final RotacaoDaImagem rotacao;

  /// Inverte o eixo X da imagem em pé (câmera frontal).
  final bool espelhar;

  final ModoDeEscala modo;

  double get larguraEmPe => rotacao.trocaLados ? alturaBruta : larguraBruta;

  double get alturaEmPe => rotacao.trocaLados ? larguraBruta : alturaBruta;

  /// `FILL_CENTER` usa a maior escala (a imagem cobre a tela). `FIT_CENTER`
  /// usa a menor (a imagem cabe inteira na tela).
  double get escala {
    final emX = larguraTela / larguraEmPe;
    final emY = alturaTela / alturaEmPe;
    return switch (modo) {
      ModoDeEscala.preencherCentro => math.max(emX, emY),
      ModoDeEscala.ajustarCentro => math.min(emX, emY),
    };
  }

  /// Negativo em FILL_CENTER (a imagem passa da tela), positivo ou zero em
  /// FIT_CENTER (faixas vazias).
  double get deslocamentoX => (larguraTela - larguraEmPe * escala) / 2;

  double get deslocamentoY => (alturaTela - alturaEmPe * escala) / 2;

  /// A área da tela, para testar se algo ficou visível.
  Retangulo get tela => Retangulo(0, 0, larguraTela, alturaTela);

  /// Onde a imagem analisada inteira cai na tela. Em FILL_CENTER, ela passa
  /// das bordas da tela.
  Retangulo get areaDaImagemNaTela =>
      paraTela(Retangulo(0, 0, larguraEmPe, alturaEmPe));

  /// Passo 1: gira um ponto do buffer bruto para a imagem em pé.
  ///
  /// Num giro horário de 90°, o topo do buffer vira o lado direito: o canto
  /// bruto (0, 0) vai para (alturaBruta, 0).
  Ponto pontoBrutoParaEmPe(Ponto bruto) => switch (rotacao) {
    RotacaoDaImagem.graus0 => bruto,
    RotacaoDaImagem.graus90 => Ponto(alturaBruta - bruto.y, bruto.x),
    RotacaoDaImagem.graus180 => Ponto(
      larguraBruta - bruto.x,
      alturaBruta - bruto.y,
    ),
    RotacaoDaImagem.graus270 => Ponto(bruto.y, larguraBruta - bruto.x),
  };

  /// Passos 2 e 3: leva um ponto da imagem em pé (o referencial das caixas
  /// do ML Kit) para a tela.
  Ponto pontoEmPeParaTela(Ponto emPe) {
    final x = espelhar ? larguraEmPe - emPe.x : emPe.x;
    return Ponto(x * escala + deslocamentoX, emPe.y * escala + deslocamentoY);
  }

  /// Os 3 passos: leva um ponto do buffer bruto para a tela.
  Ponto pontoBrutoParaTela(Ponto bruto) =>
      pontoEmPeParaTela(pontoBrutoParaEmPe(bruto));

  /// Leva uma caixa da imagem em pé (por exemplo, do ML Kit) para a tela.
  ///
  /// Converte os 2 cantos opostos e monta o retângulo de novo, porque o
  /// espelho troca a esquerda com a direita.
  Retangulo paraTela(Retangulo emPe) => Retangulo.entre(
    pontoEmPeParaTela(emPe.superiorEsquerdo),
    pontoEmPeParaTela(emPe.inferiorDireito),
  );

  /// Leva uma caixa do buffer bruto para a tela. A rotação também troca os
  /// lados de lugar, e o [Retangulo.entre] corrige a ordem.
  Retangulo retanguloBrutoParaTela(Retangulo bruto) => Retangulo.entre(
    pontoBrutoParaTela(bruto.superiorEsquerdo),
    pontoBrutoParaTela(bruto.inferiorDireito),
  );

  /// `true` se uma parte de [naTela] aparece na tela. Em FILL_CENTER, as
  /// caixas da área cortada dão `false`.
  bool visivel(Retangulo naTela) => naTela.sobrepoe(tela);
}
