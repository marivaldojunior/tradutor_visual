import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradutor_visual_app/src/features/modelos/modelos_page.dart';
import 'package:tradutor_visual_app/src/infra/informacoes_do_aparelho_nativo.dart';
import 'package:tradutor_visual_app/src/providers.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';
import 'package:tradutor_visual_native/tradutor_visual_native.dart';

void main() {
  const mb = 1024 * 1024;
  late ServicoDeTraducaoFake servico;
  late InformacoesDoAparelhoFake aparelho;

  setUp(() {
    servico = ServicoDeTraducaoFake(baixados: {'en', 'pt', 'ja'});
    aparelho = InformacoesDoAparelhoFake(espacoLivreBytes: 3 * 1024 * mb);
  });

  Future<void> abrir(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1080, 2400)
      ..devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          servicoDeTraducaoProvider.overrideWithValue(servico),
          informacoesDoAparelhoProvider.overrideWithValue(aparelho),
        ],
        child: const MaterialApp(home: ModelosPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tocar(WidgetTester tester, String tooltip) async {
    await tester.tap(find.byTooltip(tooltip));
    await tester.pumpAndSettle();
  }

  testWidgets('mostra a rede, o espaço e os modelos baixados primeiro', (
    tester,
  ) async {
    await abrir(tester);

    expect(find.text('Rede: Wi-Fi'), findsOneWidget);
    expect(find.text('Espaço livre: 3,0 GB'), findsOneWidget);
    expect(find.text('Vem com o app'), findsOneWidget);
    // O inglês não tem botão de apagar.
    expect(find.byTooltip('Apagar Inglês'), findsNothing);
    expect(find.byTooltip('Apagar Japonês'), findsOneWidget);
    expect(find.byTooltip('Baixar Francês'), findsOneWidget);

    final titulos = tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((t) => (t.title! as Text).data)
        .toList();
    // O português é o destino e está baixado: vem antes dos não baixados.
    expect(
      titulos.indexOf('Português (destino)'),
      lessThan(titulos.indexOf('Francês')),
    );
  });

  testWidgets('no Wi-Fi, baixa o modelo e atualiza a lista', (tester) async {
    await abrir(tester);
    await tocar(tester, 'Baixar Francês');

    expect(servico.downloads.single.origem, 'fr');
    expect(servico.downloads.single.permitirDadosMoveis, isFalse);
    expect(find.byTooltip('Apagar Francês'), findsOneWidget);
  });

  testWidgets('nos dados móveis, só baixa com a permissão', (tester) async {
    aparelho.rede = TipoDeRede.dadosMoveis;
    await abrir(tester);

    await tocar(tester, 'Baixar Francês');
    expect(servico.downloads, isEmpty);
    expect(
      find.text('Conecte-se a um Wi-Fi ou permita os dados móveis.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Permitir dados móveis'));
    await tester.pumpAndSettle();
    await tocar(tester, 'Baixar Francês');
    expect(servico.downloads.single.permitirDadosMoveis, isTrue);
  });

  testWidgets('sem espaço, explica quanto falta e não baixa', (tester) async {
    aparelho.espacoLivreBytes = 100 * mb;
    await abrir(tester);

    await tocar(tester, 'Baixar Francês');
    expect(servico.downloads, isEmpty);
    expect(
      find.textContaining('precisa de 230 MB livres, e o aparelho tem 100 MB'),
      findsOneWidget,
    );
  });

  testWidgets('apagar pede confirmação, e o destino traz um aviso', (
    tester,
  ) async {
    await abrir(tester);

    await tocar(tester, 'Apagar Japonês');
    expect(find.textContaining('idioma de destino'), findsNothing);
    await tester.tap(find.text('Apagar'));
    await tester.pumpAndSettle();
    expect(servico.apagados, ['ja']);
    expect(find.byTooltip('Baixar Japonês'), findsOneWidget);

    await tocar(tester, 'Apagar Português');
    expect(find.textContaining('Este é o idioma de destino'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(servico.apagados, ['ja']);
  });

  test('o adapter converte cada tipo de rede', () {
    expect(
      [
        for (final r in TipoDeRedeMsg.values)
          InformacoesDoAparelhoNativo.converterRede(r),
      ],
      [
        TipoDeRede.wifi,
        TipoDeRede.dadosMoveis,
        TipoDeRede.outra,
        TipoDeRede.nenhuma,
      ],
    );
  });
}
