import 'package:material_ui/material_ui.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

/// Desenha a tradução **no lugar** do texto original.
///
/// Para cada bloco com tradução: um fundo claro cobre a caixa do original,
/// e a tradução é escrita por cima, com a fonte do tamanho que cabe na
/// caixa. Os blocos sem tradução ganham só um contorno, com a cor da
/// situação (esperando, traduzindo, sem modelo, erro).
///
/// A caixa vai para a tela com o `ConversorDeCoordenadas` da Fase 2, com a
/// rotação e a lente **do frame**. Os blocos que sumiram há pouco (dentro
/// da tolerância do estabilizador) continuam no referencial do último
/// frame: o estabilizador recomeça a lista quando o referencial muda.
class PintorDeTraducoes extends CustomPainter {
  PintorDeTraducoes({
    required this.quadro,
    this.modo = ModoDeEscala.preencherCentro,
  });

  final QuadroTraduzido quadro;

  /// Precisa ser o mesmo `scaleType` do `PreviewView` nativo.
  final ModoDeEscala modo;

  static const _corDoFundo = Color(0xF2FFFFFF);
  static const _estiloDaTraducao = TextStyle(
    color: Color(0xFF111111),
    fontWeight: FontWeight.w500,
    // Linhas mais juntas: a caixa do original costuma ser baixa.
    height: 1.1,
  );

  /// Abaixo disso o texto fica ilegível. Se nem assim cabe, o texto é
  /// cortado na borda da caixa.
  static const fonteMinima = 8.0;
  static const fonteMaxima = 64.0;

  /// Tamanho da fonte por texto e caixa. A busca binária faz cerca de 7
  /// layouts por bloco, e cada frame redesenha todos os blocos. Com o
  /// cache, um cardápio parado não repete a conta.
  static final _tamanhos = CacheLru<String, double>(limite: 300);

  @override
  void paint(Canvas canvas, Size size) {
    final frame = quadro.frame;
    if (frame == null || frame.larguraBruta == 0) return;

    final conversor = ConversorDeCoordenadas.paraFrame(
      frame,
      larguraTela: size.width,
      alturaTela: size.height,
      modo: modo,
    );
    for (final bloco in quadro.blocos) {
      final r = conversor.paraTela(bloco.bloco.retangulo);
      if (!conversor.visivel(r)) continue;
      final caixa = Rect.fromLTWH(r.esquerda, r.topo, r.largura, r.altura);
      final traducao = bloco.traducao;
      // "pendente" com tradução: o texto do OCR mudou um pouco. A tradução
      // antiga fica até a nova chegar, para não piscar.
      if (traducao != null &&
          (bloco.situacao == SituacaoDaTraducao.traduzido ||
              bloco.situacao == SituacaoDaTraducao.pendente)) {
        _desenharTraducao(canvas, caixa, traducao);
      } else {
        canvas.drawRect(caixa, _contorno(bloco.situacao));
      }
    }
  }

  void _desenharTraducao(Canvas canvas, Rect caixa, String traducao) {
    // A caixa do ML Kit encosta nas letras. Um pouco de folga cobre as
    // bordas do texto original.
    final fundo = caixa.inflate(2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(fundo, const Radius.circular(4)),
      Paint()..color = _corDoFundo,
    );

    final tamanho = tamanhoQueCabe(traducao, caixa.size);
    final pintor = _layout(traducao, tamanho, caixa.width);
    canvas
      ..save()
      ..clipRect(fundo);
    pintor.paint(
      canvas,
      Offset(
        caixa.left + (caixa.width - pintor.width) / 2,
        caixa.top + (caixa.height - pintor.height) / 2,
      ),
    );
    canvas.restore();
    pintor.dispose();
  }

  /// O maior tamanho de fonte em que [texto] cabe em [caixa], com quebra de
  /// linha. Fica entre [fonteMinima] e [fonteMaxima].
  ///
  /// A caixa entra arredondada para baixo em passos de 4 px. A suavização
  /// do estabilizador muda a caixa um pouco a cada frame. Sem o
  /// arredondamento, o cache nunca acertaria, e a fonte mudaria de tamanho
  /// sem parar.
  static double tamanhoQueCabe(String texto, Size caixa) {
    final largura = (caixa.width / 4).floorToDouble() * 4;
    final altura = (caixa.height / 4).floorToDouble() * 4;
    final chave = '$texto|$largura|$altura';
    final guardado = _tamanhos.buscar(chave);
    if (guardado != null) return guardado;

    var menor = fonteMinima;
    var maior = fonteMaxima;
    // 7 passos: a diferença final fica abaixo de 0,5 pt.
    for (var i = 0; i < 7; i++) {
      final meio = (menor + maior) / 2;
      final pintor = _layout(texto, meio, largura);
      final cabe = pintor.height <= altura && pintor.width <= largura;
      pintor.dispose();
      if (cabe) {
        menor = meio;
      } else {
        maior = meio;
      }
    }
    _tamanhos.guardar(chave, menor);
    return menor;
  }

  static TextPainter _layout(String texto, double tamanho, double largura) =>
      TextPainter(
        text: TextSpan(
          text: texto,
          style: _estiloDaTraducao.copyWith(fontSize: tamanho),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: largura < 1 ? 1 : largura);

  static Paint _contorno(SituacaoDaTraducao situacao) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..color = switch (situacao) {
      SituacaoDaTraducao.aguardandoEstabilidade => const Color(0x88FFFFFF),
      SituacaoDaTraducao.pendente => Colors.amberAccent,
      SituacaoDaTraducao.faltaModelo => Colors.orangeAccent,
      SituacaoDaTraducao.falhou => Colors.redAccent,
      SituacaoDaTraducao.mesmoIdioma ||
      SituacaoDaTraducao.idiomaIndefinido ||
      SituacaoDaTraducao.traduzido => Colors.lightGreenAccent,
    };

  /// Redesenha com um quadro novo (frame, tradução, download) ou com outro
  /// modo do preview.
  @override
  bool shouldRepaint(PintorDeTraducoes antigo) =>
      antigo.quadro != quadro || antigo.modo != modo;
}
