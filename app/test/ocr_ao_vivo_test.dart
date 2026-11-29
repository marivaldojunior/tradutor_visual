import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradutor_visual_app/src/features/ocr/ocr_ao_vivo_page.dart';
import 'package:tradutor_visual_app/src/providers.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

void main() {
  testWidgets('mostra os blocos do último frame', (tester) async {
    final fonte = FonteDeFramesDeTextoFake();
    addTearDown(fonte.fechar);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [fonteDeFramesProvider.overrideWithValue(fonte)],
        child: const MaterialApp(
          home: OcrAoVivoPage(preview: ColoredBox(color: Colors.black)),
        ),
      ),
    );
    expect(find.text('Aponte a câmera para um texto.'), findsOneWidget);

    fonte.emitir(
      const FrameDeTexto(
        larguraImagem: 480,
        alturaImagem: 640,
        blocos: [
          BlocoDeTexto(texto: 'MENU', retangulo: Retangulo(10, 10, 100, 30)),
          BlocoDeTexto(
            texto: 'Café\n5,00',
            retangulo: Retangulo(10, 60, 100, 30),
          ),
        ],
      ),
    );
    await tester.pump();

    expect(find.text('2 blocos: MENU · Café 5,00'), findsOneWidget);
  });

  test('o pintor só redesenha com um frame novo', () {
    const frame = FrameDeTexto(larguraImagem: 1, alturaImagem: 1, blocos: []);
    final pintor = PintorDeBlocos(frame: frame);

    expect(pintor.shouldRepaint(PintorDeBlocos(frame: frame)), isFalse);
    expect(pintor.shouldRepaint(PintorDeBlocos(frame: null)), isTrue);
  });
}
