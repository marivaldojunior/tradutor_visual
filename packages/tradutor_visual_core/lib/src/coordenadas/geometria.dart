import 'dart:math' as math;

/// Ponto em pixels, com a origem no canto superior esquerdo.
final class Ponto {
  const Ponto(this.x, this.y);

  final double x;
  final double y;

  @override
  bool operator ==(Object other) =>
      other is Ponto && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'Ponto($x, $y)';
}

/// Retângulo em pixels, com a origem no canto superior esquerdo.
final class Retangulo {
  const Retangulo(this.esquerda, this.topo, this.largura, this.altura);

  /// Retângulo que tem [a] e [b] como cantos opostos, em qualquer ordem.
  ///
  /// A rotação e o espelho trocam os lados de lugar (a esquerda pode virar a
  /// direita). Por isso o conversor leva os 2 cantos e monta o retângulo
  /// aqui, sempre com largura e altura positivas.
  factory Retangulo.entre(Ponto a, Ponto b) {
    final esquerda = math.min(a.x, b.x);
    final topo = math.min(a.y, b.y);
    return Retangulo(
      esquerda,
      topo,
      math.max(a.x, b.x) - esquerda,
      math.max(a.y, b.y) - topo,
    );
  }

  final double esquerda;
  final double topo;
  final double largura;
  final double altura;

  double get direita => esquerda + largura;
  double get base => topo + altura;

  Ponto get superiorEsquerdo => Ponto(esquerda, topo);
  Ponto get inferiorDireito => Ponto(direita, base);

  /// `true` se os 2 retângulos têm uma área em comum. Encostar só na borda
  /// não conta.
  bool sobrepoe(Retangulo outro) =>
      esquerda < outro.direita &&
      outro.esquerda < direita &&
      topo < outro.base &&
      outro.topo < base;

  double get area => largura * altura;

  /// Área em comum com [outro], ou 0 sem sobreposição.
  double areaEmComum(Retangulo outro) {
    final l = math.max(
      0.0,
      math.min(direita, outro.direita) - math.max(esquerda, outro.esquerda),
    );
    final a = math.max(
      0.0,
      math.min(base, outro.base) - math.max(topo, outro.topo),
    );
    return l * a;
  }

  /// IoU (*intersection over union*): a área em comum dividida pela área
  /// total coberta pelos 2. Vale 1 para retângulos iguais e 0 sem
  /// sobreposição.
  ///
  /// O IoU não depende da escala: 2 caixas que mudam de tamanho junto (o
  /// usuário aproxima a câmera) mantêm o valor. Uma distância entre centros
  /// em pixels precisaria de um limite diferente para cada distância.
  double iou(Retangulo outro) {
    final comum = areaEmComum(outro);
    if (comum == 0) return 0;
    return comum / (area + outro.area - comum);
  }

  /// Interpola entre este retângulo ([t] = 0) e [outro] ([t] = 1).
  Retangulo interpolar(Retangulo outro, double t) => Retangulo(
    esquerda + (outro.esquerda - esquerda) * t,
    topo + (outro.topo - topo) * t,
    largura + (outro.largura - largura) * t,
    altura + (outro.altura - altura) * t,
  );

  /// Escala o retângulo, por exemplo da resolução da imagem analisada para a
  /// resolução da tela. Para levar uma caixa da câmera até a tela, use o
  /// `ConversorDeCoordenadas`: ele também faz a rotação, o espelho e o crop.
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
