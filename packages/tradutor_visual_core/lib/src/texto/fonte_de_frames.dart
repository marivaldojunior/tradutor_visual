import 'dart:async';

import 'bloco_de_texto.dart';

/// Resultado do OCR de um frame.
final class FrameDeTexto {
  const FrameDeTexto({
    required this.larguraImagem,
    required this.alturaImagem,
    required this.blocos,
  });

  /// Tamanho da imagem analisada, na orientação "em pé". O
  /// `ConversorDeCoordenadas` usa este tamanho para levar as caixas à tela.
  final double larguraImagem;
  final double alturaImagem;
  final List<BlocoDeTexto> blocos;
}

/// Fonte dos frames analisados (câmera nativa ou fake de teste).
abstract interface class FonteDeFramesDeTexto {
  Stream<FrameDeTexto> get frames;

  Future<void> pausar();

  Future<void> retomar();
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
}
