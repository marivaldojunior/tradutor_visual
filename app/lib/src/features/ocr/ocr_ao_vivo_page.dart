import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';
import 'package:tradutor_visual_native/tradutor_visual_native.dart';

import '../../providers.dart';
import 'configuracao_da_camera.dart';
import 'depuracao_do_overlay.dart';

/// OCR ao vivo. O preview nativo fica embaixo, e um `CustomPaint` desenha as
/// caixas dos blocos de texto por cima.
///
/// Fase 2: troca de lente, modo do preview (FILL/FIT) e modo de depuração.
class OcrAoVivoPage extends ConsumerStatefulWidget {
  /// [preview] existe para os testes: o `AndroidView` real não roda no
  /// ambiente de teste do Flutter.
  const OcrAoVivoPage({super.key, this.preview = const CameraPreviewNativa()});

  final Widget preview;

  @override
  ConsumerState<OcrAoVivoPage> createState() => _OcrAoVivoPageState();
}

class _OcrAoVivoPageState extends ConsumerState<OcrAoVivoPage> {
  @override
  void initState() {
    super.initState();
    ref.read(configuracaoDaCameraProvider.notifier).sincronizar();
  }

  @override
  Widget build(BuildContext context) {
    final frame = ref.watch(frameDeTextoProvider).value;
    final config = ref.watch(configuracaoDaCameraProvider);
    final notifier = ref.read(configuracaoDaCameraProvider.notifier);
    final ferramentas = ref.watch(ambienteProvider).ferramentasDeDepuracao;
    final depurando = ferramentas && config.depuracao;
    final tema = Theme.of(context);
    final preencher = config.modoDeEscala == ModoDeEscala.preencherCentro;

    return Scaffold(
      appBar: AppBar(
        title: const Text('OCR ao vivo'),
        actions: [
          IconButton(
            tooltip: config.lente == LenteDaCamera.traseira
                ? 'Usar a câmera frontal'
                : 'Usar a câmera traseira',
            icon: const Icon(Icons.cameraswitch_outlined),
            onPressed: notifier.alternarLente,
          ),
          IconButton(
            tooltip: preencher
                ? 'Mostrar a imagem inteira (FIT_CENTER)'
                : 'Preencher a tela (FILL_CENTER)',
            icon: Icon(
              preencher ? Icons.fit_screen_outlined : Icons.fullscreen,
            ),
            onPressed: notifier.alternarModoDeEscala,
          ),
          if (ferramentas)
            IconButton(
              tooltip: config.depuracao
                  ? 'Desligar a depuração'
                  : 'Ligar a depuração',
              icon: Icon(config.depuracao ? Icons.grid_off : Icons.grid_on),
              onPressed: notifier.alternarDepuracao,
            ),
        ],
      ),
      // O LayoutBuilder dá o tamanho do preview para o painel. Os pintores
      // recebem o mesmo tamanho em `paint`.
      body: LayoutBuilder(
        builder: (context, restricoes) => Stack(
          fit: StackFit.expand,
          children: [
            widget.preview,
            // IgnorePointer: o overlay não pode roubar os toques do preview.
            IgnorePointer(
              child: CustomPaint(
                painter: PintorDeBlocos(
                  frame: frame,
                  modo: config.modoDeEscala,
                ),
              ),
            ),
            if (depurando) ...[
              IgnorePointer(
                child: CustomPaint(
                  painter: PintorDeDepuracao(
                    frame: frame,
                    modo: config.modoDeEscala,
                  ),
                ),
              ),
              Positioned(
                top: 8,
                left: 8,
                right: 8,
                child: IgnorePointer(
                  child: PainelDeDepuracao(
                    frame: frame,
                    modo: config.modoDeEscala,
                    tamanhoDoPreview: restricoes.biggest,
                  ),
                ),
              ),
            ],
            Positioned(
              left: 16,
              right: 16,
              bottom: 24,
              child: Card(
                color: tema.colorScheme.surface.withValues(alpha: 0.9),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    frame == null || frame.blocos.isEmpty
                        ? 'Aponte a câmera para um texto.'
                        : '${frame.blocos.length} blocos: '
                              '${frame.blocos.map((b) => b.texto.replaceAll('\n', ' ')).join(' · ')}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Desenha um retângulo por bloco de texto, já convertido para a tela.
///
/// O pintor recebe o tamanho real do widget em [paint] (`size`). Por isso a
/// conversão acontece aqui, e não no provider: o tamanho da tela muda com a
/// rotação do aparelho e com a barra do sistema.
class PintorDeBlocos extends CustomPainter {
  PintorDeBlocos({
    required this.frame,
    this.modo = ModoDeEscala.preencherCentro,
  });

  final FrameDeTexto? frame;

  /// Precisa ser o mesmo `scaleType` do `PreviewView` nativo.
  final ModoDeEscala modo;

  static final _contorno = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..color = Colors.lightGreenAccent;

  static final _fundo = Paint()..color = const Color(0x3300FF00);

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
    for (final bloco in atual.blocos) {
      final r = conversor.paraTela(bloco.retangulo);
      final retangulo = Rect.fromLTWH(r.esquerda, r.topo, r.largura, r.altura);
      canvas
        ..drawRect(retangulo, _fundo)
        ..drawRect(retangulo, _contorno);
    }
  }

  /// Só redesenha com um frame novo ou com outro modo do preview.
  @override
  bool shouldRepaint(PintorDeBlocos antigo) =>
      antigo.frame != frame || antigo.modo != modo;
}
