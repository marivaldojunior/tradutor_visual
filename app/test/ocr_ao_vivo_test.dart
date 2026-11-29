import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradutor_visual_app/src/ambiente.dart';
import 'package:tradutor_visual_app/src/features/ocr/depuracao_do_overlay.dart';
import 'package:tradutor_visual_app/src/features/ocr/ocr_ao_vivo_page.dart';
import 'package:tradutor_visual_app/src/providers.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

/// Traseira, aparelho em pé: o buffer chega deitado e gira 90°.
const _frameEmPe = FrameDeTexto(
  larguraBruta: 1280,
  alturaBruta: 960,
  rotacao: RotacaoDaImagem.graus90,
  larguraPreview: 1440,
  alturaPreview: 1080,
  blocos: [
    BlocoDeTexto(texto: 'MENU', retangulo: Retangulo(10, 10, 100, 30)),
    BlocoDeTexto(texto: 'Café\n5,00', retangulo: Retangulo(10, 60, 100, 30)),
  ],
);

void main() {
  late FonteDeFramesDeTextoFake fonte;
  late ControleDaCameraFake controle;

  setUp(() {
    fonte = FonteDeFramesDeTextoFake();
    controle = ControleDaCameraFake();
  });

  tearDown(() => fonte.fechar());

  Future<void> abrir(
    WidgetTester tester, {
    Ambiente ambiente = Ambiente.dev,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fonteDeFramesProvider.overrideWithValue(fonte),
          controleDaCameraProvider.overrideWithValue(controle),
          ambienteProvider.overrideWithValue(ambiente),
        ],
        child: const MaterialApp(
          home: OcrAoVivoPage(preview: ColoredBox(color: Colors.black)),
        ),
      ),
    );
  }

  testWidgets('mostra os blocos do último frame', (tester) async {
    await abrir(tester);
    expect(find.text('Aponte a câmera para um texto.'), findsOneWidget);

    fonte.emitir(_frameEmPe);
    await tester.pump();

    expect(find.text('2 blocos: MENU · Café 5,00'), findsOneWidget);
  });

  testWidgets('ao abrir, manda a lente e o modo atuais para o nativo', (
    tester,
  ) async {
    await abrir(tester);
    await tester.pump();

    expect(controle.lentes, [LenteDaCamera.traseira]);
    expect(controle.modos, [ModoDeEscala.preencherCentro]);
  });

  testWidgets('o botão troca a lente e volta', (tester) async {
    await abrir(tester);

    await tester.tap(find.byTooltip('Usar a câmera frontal'));
    await tester.pump();
    expect(controle.lentes.last, LenteDaCamera.frontal);
    expect(find.byTooltip('Usar a câmera traseira'), findsOneWidget);

    await tester.tap(find.byTooltip('Usar a câmera traseira'));
    await tester.pump();
    expect(controle.lentes.last, LenteDaCamera.traseira);
  });

  testWidgets('o botão alterna entre FILL_CENTER e FIT_CENTER', (tester) async {
    await abrir(tester);

    await tester.tap(find.byTooltip('Mostrar a imagem inteira (FIT_CENTER)'));
    await tester.pump();

    expect(controle.modos.last, ModoDeEscala.ajustarCentro);
    expect(find.byTooltip('Preencher a tela (FILL_CENTER)'), findsOneWidget);
  });

  testWidgets('a depuração mostra a rotação e os tamanhos', (tester) async {
    await abrir(tester);
    fonte.emitir(_frameEmPe);
    await tester.pump();
    expect(find.byType(PainelDeDepuracao), findsNothing);

    await tester.tap(find.byTooltip('Ligar a depuração'));
    await tester.pump();

    expect(find.byType(PainelDeDepuracao), findsOneWidget);
    expect(find.text('Rotação do frame: 90°'), findsOneWidget);
    expect(
      find.text('Imagem bruta: 1280 × 960 · em pé: 960 × 1280'),
      findsOneWidget,
    );
    expect(find.text('Preview (stream): 1440 × 1080'), findsOneWidget);
    expect(find.textContaining('Preview na tela: '), findsOneWidget);
    expect(find.text('Lente: traseira · espelho: não'), findsOneWidget);
  });

  testWidgets('o prod não mostra o botão de depuração', (tester) async {
    await abrir(tester, ambiente: Ambiente.prod);

    expect(find.byTooltip('Ligar a depuração'), findsNothing);
    expect(find.byTooltip('Usar a câmera frontal'), findsOneWidget);
  });

  group('PainelDeDepuracao.linhas', () {
    test('sem frame, mostra o tamanho do preview e espera', () {
      final linhas = PainelDeDepuracao.linhas(
        null,
        ModoDeEscala.ajustarCentro,
        const Size(400, 800),
        2,
      );

      expect(linhas, [
        'Preview na tela: 400 × 800 dp (800 × 1600 px)',
        'Modo: FIT_CENTER',
        'Esperando o primeiro frame…',
      ]);
    });

    test('conta os blocos que o FILL_CENTER cortou', () {
      // Em pé: 300x400 numa tela 300x800. FILL corta 150 px de cada lado
      // (na escala 2), então a faixa x < 75 da imagem fica fora da tela.
      const frame = FrameDeTexto(
        larguraBruta: 400,
        alturaBruta: 300,
        rotacao: RotacaoDaImagem.graus90,
        lente: LenteDaCamera.frontal,
        blocos: [
          BlocoDeTexto(texto: 'fora', retangulo: Retangulo(0, 100, 50, 10)),
          BlocoDeTexto(texto: 'dentro', retangulo: Retangulo(140, 100, 20, 10)),
        ],
      );

      final linhas = PainelDeDepuracao.linhas(
        frame,
        ModoDeEscala.preencherCentro,
        const Size(300, 800),
        1,
      );

      expect(linhas, contains('Lente: frontal · espelho: sim'));
      expect(linhas, contains('Rotação do frame: 90°'));
      expect(linhas, contains('Modo: FILL_CENTER · escala 2.000'));
      expect(linhas, contains('Deslocamento: X -150.0 · Y 0.0 dp'));
      expect(linhas, contains('Blocos: 2 · fora da tela: 1'));
      expect(linhas, contains('Preview (stream): desconhecido'));
    });
  });

  group('pintores', () {
    test('PintorDeBlocos só redesenha com outro frame ou outro modo', () {
      const frame = FrameDeTexto(larguraBruta: 1, alturaBruta: 1, blocos: []);
      final pintor = PintorDeBlocos(frame: frame);

      expect(pintor.shouldRepaint(PintorDeBlocos(frame: frame)), isFalse);
      expect(pintor.shouldRepaint(PintorDeBlocos(frame: null)), isTrue);
      expect(
        pintor.shouldRepaint(
          PintorDeBlocos(frame: frame, modo: ModoDeEscala.ajustarCentro),
        ),
        isTrue,
      );
    });

    test('PintorDeDepuracao só redesenha com outro frame ou outro modo', () {
      final pintor = PintorDeDepuracao(
        frame: _frameEmPe,
        modo: ModoDeEscala.preencherCentro,
      );

      expect(
        pintor.shouldRepaint(
          PintorDeDepuracao(
            frame: _frameEmPe,
            modo: ModoDeEscala.preencherCentro,
          ),
        ),
        isFalse,
      );
      expect(
        pintor.shouldRepaint(
          PintorDeDepuracao(
            frame: _frameEmPe,
            modo: ModoDeEscala.ajustarCentro,
          ),
        ),
        isTrue,
      );
    });

    testWidgets('o pintor de depuração desenha nos 4 modos sem erro', (
      tester,
    ) async {
      for (final lente in LenteDaCamera.values) {
        for (final modo in ModoDeEscala.values) {
          await tester.pumpWidget(
            CustomPaint(
              size: const Size(300, 600),
              painter: PintorDeDepuracao(
                frame: FrameDeTexto(
                  larguraBruta: 400,
                  alturaBruta: 300,
                  rotacao: RotacaoDaImagem.graus270,
                  lente: lente,
                  blocos: const [],
                ),
                modo: modo,
              ),
            ),
          );
          expect(tester.takeException(), isNull);
        }
      }
    });
  });
}
