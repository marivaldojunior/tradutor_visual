import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradutor_visual_app/src/ambiente.dart';
import 'package:tradutor_visual_app/src/features/ocr/ocr_ao_vivo_page.dart';
import 'package:tradutor_visual_app/src/features/traducao/idioma_de_destino.dart';
import 'package:tradutor_visual_app/src/features/traducao/pintor_de_traducoes.dart';
import 'package:tradutor_visual_app/src/providers.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

const _frase = 'Soup of the day with fresh bread';

/// Um frame novo a cada chamada, como na câmera real.
FrameDeTexto _frame([String texto = _frase]) => FrameDeTexto(
  larguraBruta: 1280,
  alturaBruta: 960,
  rotacao: RotacaoDaImagem.graus90,
  blocos: [
    BlocoDeTexto(texto: texto, retangulo: const Retangulo(100, 200, 500, 80)),
  ],
);

/// PNG transparente de 1 × 1 pixel.
final _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

void main() {
  late FonteDeFramesDeTextoFake fonte;
  late ControleDaCameraFake controle;
  late ServicoDeTraducaoFake servico;

  setUp(() {
    fonte = FonteDeFramesDeTextoFake();
    controle = ControleDaCameraFake();
    servico = ServicoDeTraducaoFake(
      identificar: (texto) => const [IdiomaIdentificado('en', 0.9)],
    );
  });

  tearDown(() => fonte.fechar());

  Future<void> abrir(WidgetTester tester) async {
    // Uma tela alta, para o painel inferior caber com o aviso de download.
    tester.view
      ..physicalSize = const Size(1080, 2400)
      ..devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fonteDeFramesProvider.overrideWithValue(fonte),
          controleDaCameraProvider.overrideWithValue(controle),
          servicoDeTraducaoProvider.overrideWithValue(servico),
          ambienteProvider.overrideWithValue(Ambiente.prod),
        ],
        child: const MaterialApp(
          home: OcrAoVivoPage(preview: ColoredBox(color: Colors.black)),
        ),
      ),
    );
  }

  /// 2 pumps por frame: o primeiro entrega o frame, e o segundo desenha o
  /// estado que a tradução (assíncrona) mudou depois.
  Future<void> emitir(WidgetTester tester, {int vezes = 1}) async {
    for (var i = 0; i < vezes; i++) {
      fonte.emitir(_frame());
      await tester.pump();
      await tester.pump();
    }
  }

  QuadroTraduzido quadroPintado(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((w) => w.painter)
      .whereType<PintorDeTraducoes>()
      .single
      .quadro;

  testWidgets('traduz o bloco depois de 3 frames e pinta a tradução', (
    tester,
  ) async {
    await abrir(tester);

    await emitir(tester, vezes: 2);
    expect(quadroPintado(tester).blocos.single.traducao, isNull);

    await emitir(tester);
    final bloco = quadroPintado(tester).blocos.single;
    expect(bloco.traducao, '[en→pt] $_frase');
    expect(find.text('1 blocos · 1 traduzidos para português'), findsOneWidget);
    expect(servico.textosTraduzidos, [_frase]);
  });

  testWidgets('o seletor troca o idioma de destino', (tester) async {
    await abrir(tester);
    expect(find.text('PT'), findsOneWidget);

    await tester.tap(find.byTooltip('Idioma de destino'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Espanhol').last);
    await tester.pumpAndSettle();

    expect(find.text('ES'), findsOneWidget);
    await emitir(tester, vezes: 3);
    expect(quadroPintado(tester).blocos.single.traducao, '[en→es] $_frase');
  });

  testWidgets('congelar pausa a análise, mostra a imagem e volta', (
    tester,
  ) async {
    controle.imagemDoPreview = _png;
    await abrir(tester);
    await emitir(tester);

    await tester.tap(find.text('Congelar'));
    await tester.pump();

    expect(fonte.pausada, isTrue);
    expect(controle.capturas, 1);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Voltar ao vivo'), findsOneWidget);
    // Congelado, o bloco visto em 1 frame só também é traduzido.
    expect(quadroPintado(tester).blocos.single.traducao, '[en→pt] $_frase');
    // A lente e o modo ficam travados: o preview por baixo não pode mudar.
    final lente = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.cameraswitch_outlined),
    );
    expect(lente.onPressed, isNull);

    await tester.tap(find.text('Voltar ao vivo'));
    await tester.pump();

    expect(fonte.pausada, isFalse);
    expect(find.byType(Image), findsNothing);
    expect(find.text('Congelar'), findsOneWidget);
  });

  testWidgets('sem o modelo, pede o download só em Wi-Fi por padrão', (
    tester,
  ) async {
    servico.baixados = {'pt'};
    await abrir(tester);
    await emitir(tester, vezes: 3);

    expect(
      find.textContaining('Para traduzir do inglês para o português'),
      findsOneWidget,
    );
    expect(servico.downloads, isEmpty);

    await tester.tap(find.text('Baixar'));
    await tester.pump();
    await tester.pump();

    expect(servico.downloads.single.permitirDadosMoveis, isFalse);
    expect(find.textContaining('Para traduzir'), findsNothing);
    expect(quadroPintado(tester).blocos.single.traducao, '[en→pt] $_frase');
  });

  testWidgets('o usuário pode liberar os dados móveis', (tester) async {
    servico.baixados = {'pt'};
    await abrir(tester);
    await emitir(tester, vezes: 3);

    await tester.tap(find.text('Usar os dados móveis'));
    await tester.pump();
    await tester.tap(find.text('Baixar'));
    await tester.pump();

    expect(servico.downloads.single.permitirDadosMoveis, isTrue);
  });

  testWidgets('ao sair congelado, a análise volta', (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Congelar'));
    await tester.pump();
    expect(fonte.pausada, isTrue);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    expect(fonte.pausada, isFalse);
  });

  group('PintorDeTraducoes', () {
    test('tamanhoQueCabe cresce com a caixa e respeita os limites', () {
      final pequena = PintorDeTraducoes.tamanhoQueCabe(
        'Sopa do dia',
        const Size(80, 20),
      );
      final grande = PintorDeTraducoes.tamanhoQueCabe(
        'Sopa do dia',
        const Size(400, 100),
      );

      expect(grande, greaterThan(pequena));
      expect(pequena, greaterThanOrEqualTo(PintorDeTraducoes.fonteMinima));
      expect(grande, lessThanOrEqualTo(PintorDeTraducoes.fonteMaxima));
    });

    test('o texto cabe na caixa com o tamanho escolhido', () {
      const caixa = Size(160, 48);
      const texto = 'Sopa do dia com pão fresco';
      final tamanho = PintorDeTraducoes.tamanhoQueCabe(texto, caixa);

      final pintor = TextPainter(
        text: TextSpan(
          text: texto,
          style: TextStyle(fontSize: tamanho, height: 1.1),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: caixa.width);
      expect(pintor.height, lessThanOrEqualTo(caixa.height));
      pintor.dispose();
    });

    test('só redesenha com outro quadro ou outro modo', () {
      // Sem `const`: cada quadro é uma instância nova, como na tela.
      final quadro = QuadroTraduzido(destino: 'pt');
      final pintor = PintorDeTraducoes(quadro: quadro);

      expect(pintor.shouldRepaint(PintorDeTraducoes(quadro: quadro)), isFalse);
      expect(
        pintor.shouldRepaint(
          PintorDeTraducoes(quadro: QuadroTraduzido(destino: 'pt')),
        ),
        isTrue,
      );
      expect(
        pintor.shouldRepaint(
          PintorDeTraducoes(quadro: quadro, modo: ModoDeEscala.ajustarCentro),
        ),
        isTrue,
      );
    });

    testWidgets('pinta todas as situações sem erro', (tester) async {
      final frame = _frame();
      final quadro = QuadroTraduzido(
        destino: 'pt',
        frame: frame,
        blocos: [
          for (final (i, situacao) in SituacaoDaTraducao.values.indexed)
            BlocoTraduzido(
              id: i,
              bloco: BlocoDeTexto(
                texto: 'Bloco $i',
                retangulo: Retangulo(10, 10 + i * 60.0, 300, 50),
              ),
              estavel: true,
              situacao: situacao,
              traducao: situacao == SituacaoDaTraducao.traduzido
                  ? 'Um texto traduzido bem comprido para caber na caixa'
                  : null,
            ),
        ],
      );
      for (final modo in ModoDeEscala.values) {
        await tester.pumpWidget(
          CustomPaint(
            size: const Size(400, 800),
            painter: PintorDeTraducoes(quadro: quadro, modo: modo),
          ),
        );
        expect(tester.takeException(), isNull);
      }
    });
  });

  test('nomeDoIdioma usa o nome em português ou o código', () {
    expect(nomeDoIdioma('en'), 'Inglês');
    expect(nomeDoIdioma('sw'), 'SW');
  });
}
