import 'package:material_ui/material_ui.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

/// Desenha a grade da imagem analisada e marca os 4 cantos do buffer bruto.
///
/// Serve para conferir o alinhamento no aparelho, sem imprimir números:
/// - Em `FIT_CENTER`, o contorno da grade precisa coincidir com a borda da
///   imagem do preview (onde começam as faixas pretas). Se não coincidir, o
///   preview e a análise não têm o mesmo campo de visão.
/// - Em `FILL_CENTER`, os cantos ficam fora da tela. O marcador vazio na
///   borda mostra para que lado o canto saiu.
/// - Os rótulos usam as coordenadas do **buffer bruto**. Assim você vê onde
///   o (0,0) do sensor cai em cada rotação e com o espelho da frontal.
class PintorDeDepuracao extends CustomPainter {
  PintorDeDepuracao({required this.frame, required this.modo});

  final FrameDeTexto? frame;
  final ModoDeEscala modo;

  /// 4 divisões dão quadrados grandes o bastante para comparar com o preview.
  static const divisoes = 4;

  static const _coresDosCantos = [
    Colors.redAccent,
    Colors.yellowAccent,
    Colors.cyanAccent,
    Colors.pinkAccent,
  ];

  static final _grade = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1
    ..color = const Color(0x99FFFFFF);

  static final _borda = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..color = Colors.orangeAccent;

  @override
  void paint(Canvas canvas, Size size) {
    final atual = frame;
    if (atual == null || atual.larguraBruta == 0) return;

    final conversor = ConversorDeCoordenadas.paraFrame(
      atual,
      larguraTela: size.width,
      alturaTela: size.height,
      modo: modo,
    );
    _desenharGrade(canvas, conversor);
    _desenharCantos(canvas, size, conversor, atual);
  }

  /// A grade é desenhada no referencial em pé: as linhas ficam retas na tela
  /// em qualquer rotação.
  void _desenharGrade(Canvas canvas, ConversorDeCoordenadas conversor) {
    final largura = conversor.larguraEmPe;
    final altura = conversor.alturaEmPe;
    for (var i = 0; i <= divisoes; i++) {
      final pincel = i == 0 || i == divisoes ? _borda : _grade;
      final x = largura * i / divisoes;
      final y = altura * i / divisoes;
      canvas
        ..drawLine(
          _offset(conversor.pontoEmPeParaTela(Ponto(x, 0))),
          _offset(conversor.pontoEmPeParaTela(Ponto(x, altura))),
          pincel,
        )
        ..drawLine(
          _offset(conversor.pontoEmPeParaTela(Ponto(0, y))),
          _offset(conversor.pontoEmPeParaTela(Ponto(largura, y))),
          pincel,
        );
    }
  }

  void _desenharCantos(
    Canvas canvas,
    Size size,
    ConversorDeCoordenadas conversor,
    FrameDeTexto frame,
  ) {
    final l = frame.larguraBruta;
    final a = frame.alturaBruta;
    final cantos = [Ponto(0, 0), Ponto(l, 0), Ponto(l, a), Ponto(0, a)];
    for (var i = 0; i < cantos.length; i++) {
      final naTela = _offset(conversor.pontoBrutoParaTela(cantos[i]));
      // Meio pixel de folga: em FIT o canto cai exatamente na borda.
      final visivel = (Offset.zero & size).inflate(0.5).contains(naTela);
      final marcador = Offset(
        naTela.dx.clamp(0, size.width),
        naTela.dy.clamp(0, size.height),
      );
      final cor = _coresDosCantos[i];
      canvas.drawCircle(
        marcador,
        10,
        Paint()
          ..color = cor
          ..style = visivel ? PaintingStyle.fill : PaintingStyle.stroke
          ..strokeWidth = 3,
      );
      final rotulo =
          '(${cantos[i].x.toInt()},${cantos[i].y.toInt()})'
          '${visivel ? '' : ' fora'}';
      _escrever(canvas, size, rotulo, marcador, cor);
    }
  }

  /// O rótulo fica do lado de dentro da tela, perto do marcador.
  void _escrever(
    Canvas canvas,
    Size size,
    String texto,
    Offset marcador,
    Color cor,
  ) {
    final pintor = TextPainter(
      text: TextSpan(
        text: texto,
        style: TextStyle(
          color: cor,
          fontSize: 12,
          fontWeight: FontWeight.bold,
          backgroundColor: const Color(0xAA000000),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final x = marcador.dx < size.width / 2
        ? marcador.dx + 14
        : marcador.dx - 14 - pintor.width;
    final y = marcador.dy < size.height / 2
        ? marcador.dy + 14
        : marcador.dy - 14 - pintor.height;
    pintor
      ..paint(canvas, Offset(x, y))
      ..dispose();
  }

  static Offset _offset(Ponto p) => Offset(p.x, p.y);

  @override
  bool shouldRepaint(PintorDeDepuracao antigo) =>
      antigo.frame != frame || antigo.modo != modo;
}

/// Mostra os números da conta: rotação, tamanhos, escala e deslocamento.
///
/// O tamanho do preview na tela vem do `LayoutBuilder` da página. É o mesmo
/// tamanho que o `CustomPaint` recebe, porque os 2 estão no mesmo `Stack`.
class PainelDeDepuracao extends StatelessWidget {
  const PainelDeDepuracao({
    super.key,
    required this.frame,
    required this.modo,
    required this.tamanhoDoPreview,
  });

  final FrameDeTexto? frame;
  final ModoDeEscala modo;
  final Size tamanhoDoPreview;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Card(
      color: Colors.black.withValues(alpha: 0.7),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: DefaultTextStyle(
          style: tema.textTheme.bodySmall!.copyWith(
            color: Colors.white,
            fontFamily: 'monospace',
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final linha in linhas(frame, modo, tamanhoDoPreview, dpr))
                Text(linha),
            ],
          ),
        ),
      ),
    );
  }

  /// Público para os testes: o texto do painel sem a parte visual.
  static List<String> linhas(
    FrameDeTexto? frame,
    ModoDeEscala modo,
    Size tamanho,
    double dpr,
  ) {
    final previewNaTela =
        'Preview na tela: ${_tamanho(tamanho.width, tamanho.height)} dp '
        '(${_tamanho(tamanho.width * dpr, tamanho.height * dpr)} px)';
    final nomeDoModo = switch (modo) {
      ModoDeEscala.preencherCentro => 'FILL_CENTER',
      ModoDeEscala.ajustarCentro => 'FIT_CENTER',
    };
    if (frame == null || frame.larguraBruta == 0) {
      return [
        previewNaTela,
        'Modo: $nomeDoModo',
        'Esperando o primeiro frame…',
      ];
    }

    final conversor = ConversorDeCoordenadas.paraFrame(
      frame,
      larguraTela: tamanho.width,
      alturaTela: tamanho.height,
      modo: modo,
    );
    final foraDaTela = frame.blocos
        .where((b) => !conversor.visivel(conversor.paraTela(b.retangulo)))
        .length;
    final larguraPreview = frame.larguraPreview;
    final alturaPreview = frame.alturaPreview;
    return [
      'Lente: ${frame.lente.name} · espelho: '
          '${conversor.espelhar ? 'sim' : 'não'}',
      'Rotação do frame: ${frame.rotacao.graus}°',
      'Imagem bruta: ${_tamanho(frame.larguraBruta, frame.alturaBruta)}'
          ' · em pé: ${_tamanho(frame.larguraEmPe, frame.alturaEmPe)}',
      larguraPreview == null || alturaPreview == null
          ? 'Preview (stream): desconhecido'
          : 'Preview (stream): ${_tamanho(larguraPreview, alturaPreview)}',
      previewNaTela,
      'Modo: $nomeDoModo · escala ${conversor.escala.toStringAsFixed(3)}',
      'Deslocamento: X ${conversor.deslocamentoX.toStringAsFixed(1)} · '
          'Y ${conversor.deslocamentoY.toStringAsFixed(1)} dp',
      'Blocos: ${frame.blocos.length} · fora da tela: $foraDaTela',
    ];
  }

  static String _tamanho(double largura, double altura) =>
      '${largura.round()} × ${altura.round()}';
}
