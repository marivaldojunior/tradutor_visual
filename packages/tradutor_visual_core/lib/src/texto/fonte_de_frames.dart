import 'dart:async';

import '../camera/controle_da_camera.dart';
import '../coordenadas/rotacao_da_imagem.dart';
import '../escrita/escrita.dart';
import 'bloco_de_texto.dart';

/// Resultado do OCR de um frame, com os fatos crus da câmera.
///
/// O frame carrega a própria rotação e a própria lente. Elas mudam durante o
/// uso (o aparelho gira, o usuário troca a lente), e o OCR termina cada frame
/// com atraso. Um estado global descreveria o frame errado nesses momentos.
final class FrameDeTexto {
  const FrameDeTexto({
    required this.larguraBruta,
    required this.alturaBruta,
    required this.blocos,
    this.rotacao = RotacaoDaImagem.graus0,
    this.lente = LenteDaCamera.traseira,
    this.larguraPreview,
    this.alturaPreview,
    this.escrita = Escrita.latina,
  });

  /// Tamanho do buffer como o sensor entrega, sem rotação.
  final double larguraBruta;
  final double alturaBruta;

  /// Rotação que deixa o buffer em pé (`ImageInfo.rotationDegrees`).
  final RotacaoDaImagem rotacao;

  final LenteDaCamera lente;

  /// Resolução do stream do Preview no referencial do sensor, quando o
  /// Kotlin já a conhece. Só serve para conferir que o preview e a análise
  /// têm a mesma proporção.
  final double? larguraPreview;
  final double? alturaPreview;

  /// Blocos com as caixas no referencial da imagem em pé.
  final List<BlocoDeTexto> blocos;

  /// O modelo do OCR que leu este frame (Fase 4). O `SeletorDeEscrita` usa o
  /// campo para separar os frames de sondagem e os frames atrasados de um
  /// modelo antigo.
  final Escrita escrita;

  /// Largura da imagem depois da rotação. É o referencial das caixas.
  double get larguraEmPe => rotacao.trocaLados ? alturaBruta : larguraBruta;

  double get alturaEmPe => rotacao.trocaLados ? larguraBruta : alturaBruta;
}

/// Fonte dos frames analisados (câmera nativa ou fake de teste).
abstract interface class FonteDeFramesDeTexto {
  Stream<FrameDeTexto> get frames;

  Future<void> pausar();

  Future<void> retomar();

  /// Pede ao Kotlin o modelo do OCR desta escrita (Fase 4). Os frames
  /// seguintes chegam com `FrameDeTexto.escrita` igual a [escrita].
  Future<void> usarEscrita(Escrita escrita);
}

/// Implementação em memória para testes.
final class FonteDeFramesDeTextoFake implements FonteDeFramesDeTexto {
  final _controller = StreamController<FrameDeTexto>.broadcast();
  bool pausada = false;

  void emitir(FrameDeTexto frame) {
    if (!pausada) _controller.add(frame);
  }

  Future<void> fechar() => _controller.close();

  @override
  Stream<FrameDeTexto> get frames => _controller.stream;

  @override
  Future<void> pausar() async => pausada = true;

  @override
  Future<void> retomar() async => pausada = false;

  /// As escritas pedidas, na ordem.
  final escritasPedidas = <Escrita>[];

  @override
  Future<void> usarEscrita(Escrita escrita) async =>
      escritasPedidas.add(escrita);
}
