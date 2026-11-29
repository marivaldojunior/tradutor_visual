import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';
import 'package:tradutor_visual_native/tradutor_visual_native.dart';

import '../../providers.dart';

/// Fase 1: OCR ao vivo. O preview nativo fica embaixo, e um `CustomPaint`
/// desenha as caixas dos blocos de texto por cima.
class OcrAoVivoPage extends ConsumerWidget {
  /// [preview] existe para os testes: o `AndroidView` real não roda no
  /// ambiente de teste do Flutter.
  const OcrAoVivoPage({super.key, this.preview = const CameraPreviewNativa()});

  final Widget preview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final frame = ref.watch(frameDeTextoProvider).value;
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('OCR ao vivo')),
      body: Stack(
        fit: StackFit.expand,
        children: [
          preview,
          // IgnorePointer: o overlay não pode roubar os toques do preview.
          IgnorePointer(
            child: CustomPaint(painter: PintorDeBlocos(frame: frame)),
          ),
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
    );
  }
}

/// Desenha um retângulo por bloco de texto, já convertido para a tela.
///
/// O pintor recebe o tamanho real do widget em [paint] (`size`). Por isso a
/// conversão acontece aqui, e não no provider: o tamanho da tela muda com a
/// rotação do aparelho e com a barra do sistema.
class PintorDeBlocos extends CustomPainter {
  PintorDeBlocos({required this.frame});

  final FrameDeTexto? frame;

  static final _contorno = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..color = Colors.lightGreenAccent;

  static final _fundo = Paint()..color = const Color(0x3300FF00);

  @override
  void paint(Canvas canvas, Size size) {
    final atual = frame;
    if (atual == null || atual.larguraImagem == 0) return;

    final conversor = ConversorDeCoordenadas(
      larguraImagem: atual.larguraImagem,
      alturaImagem: atual.alturaImagem,
      larguraTela: size.width,
      alturaTela: size.height,
    );
    for (final bloco in atual.blocos) {
      final r = conversor.paraTela(bloco.retangulo);
      final retangulo = Rect.fromLTWH(r.esquerda, r.topo, r.largura, r.altura);
      canvas
        ..drawRect(retangulo, _fundo)
        ..drawRect(retangulo, _contorno);
    }
  }

  /// Só redesenha quando chega um frame novo.
  @override
  bool shouldRepaint(PintorDeBlocos antigo) => antigo.frame != frame;
}
