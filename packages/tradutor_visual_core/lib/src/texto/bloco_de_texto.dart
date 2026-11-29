import '../coordenadas/geometria.dart';

/// Bloco de texto reconhecido pelo OCR.
final class BlocoDeTexto {
  const BlocoDeTexto({
    required this.texto,
    required this.retangulo,
    this.idioma,
  });

  final String texto;

  /// Posição do bloco na imagem analisada "em pé" (não na tela). O ML Kit
  /// devolve as caixas já giradas pela `rotationDegrees` do frame.
  final Retangulo retangulo;

  /// Código BCP-47 do idioma (por exemplo, `ja`), quando já identificado.
  final String? idioma;
}
