/// Retângulo em pixels, com a origem no canto superior esquerdo.
final class Retangulo {
  const Retangulo(this.esquerda, this.topo, this.largura, this.altura);

  final double esquerda;
  final double topo;
  final double largura;
  final double altura;

  double get direita => esquerda + largura;
  double get base => topo + altura;

  /// Escala o retângulo, por exemplo da resolução da imagem analisada para a
  /// resolução da tela. A Fase 2 adiciona rotação e crop.
  Retangulo escalar(double fatorX, double fatorY) => Retangulo(
    esquerda * fatorX,
    topo * fatorY,
    largura * fatorX,
    altura * fatorY,
  );

  @override
  bool operator ==(Object other) =>
      other is Retangulo &&
      other.esquerda == esquerda &&
      other.topo == topo &&
      other.largura == largura &&
      other.altura == altura;

  @override
  int get hashCode => Object.hash(esquerda, topo, largura, altura);

  @override
  String toString() => 'Retangulo($esquerda, $topo, $largura x $altura)';
}

/// Bloco de texto reconhecido pelo OCR.
final class BlocoDeTexto {
  const BlocoDeTexto({
    required this.texto,
    required this.retangulo,
    this.idioma,
  });

  final String texto;

  /// Posição do bloco na imagem analisada (não na tela).
  final Retangulo retangulo;

  /// Código BCP-47 do idioma (por exemplo, `ja`), quando já identificado.
  final String? idioma;
}
