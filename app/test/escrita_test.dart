import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradutor_visual_app/src/ambiente.dart';
import 'package:tradutor_visual_app/src/features/ocr/ocr_ao_vivo_page.dart';
import 'package:tradutor_visual_app/src/providers.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

const _cardapio = '牛肉面 招牌菜 很好吃';

FrameDeTexto _frame(String texto, [Escrita escrita = Escrita.latina]) =>
    FrameDeTexto(
      larguraBruta: 1280,
      alturaBruta: 960,
      rotacao: RotacaoDaImagem.graus90,
      escrita: escrita,
      blocos: [
        if (texto.isNotEmpty)
          BlocoDeTexto(
            texto: texto,
            retangulo: const Retangulo(100, 200, 500, 80),
          ),
      ],
    );

void main() {
  late FonteDeFramesDeTextoFake fonte;
  late ServicoDeTraducaoFake servico;

  setUp(() {
    fonte = FonteDeFramesDeTextoFake();
    servico = ServicoDeTraducaoFake(
      identificar: (texto) => const [IdiomaIdentificado('zh', 0.9)],
      suportados: {'pt', 'zh'},
      baixados: {'pt', 'zh'},
    );
  });

  tearDown(() => fonte.fechar());

  Future<void> abrir(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1080, 2400)
      ..devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fonteDeFramesProvider.overrideWithValue(fonte),
          controleDaCameraProvider.overrideWithValue(ControleDaCameraFake()),
          servicoDeTraducaoProvider.overrideWithValue(servico),
          ambienteProvider.overrideWithValue(Ambiente.prod),
        ],
        child: const MaterialApp(
          home: OcrAoVivoPage(preview: ColoredBox(color: Colors.black)),
        ),
      ),
    );
  }

  Future<void> emitir(
    WidgetTester tester,
    FrameDeTexto frame, {
    int vezes = 1,
  }) async {
    for (var i = 0; i < vezes; i++) {
      fonte.emitir(frame);
      await tester.pump();
      await tester.pump();
    }
  }

  testWidgets('ao abrir, o Dart manda a escrita latina ao Kotlin', (
    tester,
  ) async {
    await abrir(tester);
    expect(fonte.escritasPedidas, [Escrita.latina]);
    expect(find.text('Aa'), findsOneWidget);
  });

  testWidgets('pouco texto latino sonda, e a sondagem troca para o chinês', (
    tester,
  ) async {
    await abrir(tester);

    // 8 frames latinos sem texto: o 8º pede a sondagem japonesa.
    await emitir(tester, _frame(''), vezes: 8);
    expect(fonte.escritasPedidas.last, Escrita.japonesa);

    // O modelo japonês lê só ideogramas: a escrita vai para o chinês.
    await emitir(tester, _frame(_cardapio, Escrita.japonesa));
    expect(fonte.escritasPedidas.last, Escrita.chinesa);
    expect(find.text('中'), findsOneWidget);
    expect(find.text('Escrita Chinesa'), findsOneWidget);
    // O frame da sondagem não vai para a tradução.
    expect(servico.textosTraduzidos, isEmpty);

    // Os frames do modelo chinês vão.
    await emitir(tester, _frame(_cardapio, Escrita.chinesa), vezes: 3);
    expect(servico.textosTraduzidos, [_cardapio]);
  });

  testWidgets('a escolha manual fixa o modelo do OCR', (tester) async {
    await abrir(tester);

    await tester.tap(find.byTooltip('Escrita do texto: Automática'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coreana').last);
    await tester.pumpAndSettle();

    expect(fonte.escritasPedidas.last, Escrita.coreana);
    expect(find.text('한'), findsOneWidget);

    // Com a escrita fixa, pouco texto não sonda outros modelos.
    await emitir(tester, _frame('', Escrita.coreana), vezes: 20);
    expect(fonte.escritasPedidas.last, Escrita.coreana);
  });
}
