import 'dart:typed_data';

import '../coordenadas/modo_de_escala.dart';

/// Lente da câmera.
enum LenteDaCamera {
  traseira,
  frontal;

  /// O `Preview` do CameraX espelha só a câmera frontal (padrão
  /// `MIRROR_MODE_ON_FRONT_ONLY`), como um espelho de banheiro. A análise
  /// nunca é espelhada. Por isso só a frontal precisa do espelho na conta.
  bool get espelhaPreview => this == frontal;
}

/// Comandos que o app manda para a câmera nativa.
abstract interface class ControleDaCamera {
  /// Troca a lente. Os frames da lente antiga que ainda estão no OCR chegam
  /// depois, com a lente antiga em `FrameDeTexto.lente`.
  Future<void> usarLente(LenteDaCamera lente);

  /// Muda o modo do preview nativo. O overlay precisa usar o mesmo modo na
  /// conta das coordenadas.
  Future<void> usarModoDeEscala(ModoDeEscala modo);

  /// A imagem que o preview mostra agora (JPEG), para o modo "congelar".
  /// É nula quando o preview ainda não tem imagem.
  Future<Uint8List?> capturarPreview();
}

/// Implementação em memória para testes: guarda os comandos recebidos.
final class ControleDaCameraFake implements ControleDaCamera {
  final lentes = <LenteDaCamera>[];
  final modos = <ModoDeEscala>[];

  /// O que o [capturarPreview] devolve.
  Uint8List? imagemDoPreview;
  int capturas = 0;

  @override
  Future<void> usarLente(LenteDaCamera lente) async => lentes.add(lente);

  @override
  Future<void> usarModoDeEscala(ModoDeEscala modo) async => modos.add(modo);

  @override
  Future<Uint8List?> capturarPreview() async {
    capturas++;
    return imagemDoPreview;
  }
}
