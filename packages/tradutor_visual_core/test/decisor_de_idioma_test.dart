import 'package:test/test.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

void main() {
  const decisor = DecisorDeIdioma();
  const suportados = {'pt', 'en', 'ja', 'fr'};

  String? escolher(List<IdiomaIdentificado> candidatos) =>
      decisor.escolher(candidatos, suportados: suportados);

  test('escolhe o candidato com a maior confiança', () {
    expect(
      escolher(const [
        IdiomaIdentificado('fr', 0.3),
        IdiomaIdentificado('en', 0.7),
      ]),
      'en',
    );
  });

  test('abaixo de 0,5 não decide', () {
    expect(escolher(const [IdiomaIdentificado('en', 0.49)]), isNull);
    expect(escolher(const [IdiomaIdentificado('en', 0.5)]), 'en');
  });

  test('und não decide, mesmo com confiança alta', () {
    expect(escolher(const [IdiomaIdentificado(codigoIndefinido, 1)]), isNull);
    expect(escolher(const []), isNull);
  });

  test('a forma romanizada (ja-Latn) não vai para o tradutor', () {
    expect(escolher(const [IdiomaIdentificado('ja-Latn', 0.9)]), isNull);
  });

  test('um idioma que o tradutor não aceita não decide', () {
    expect(escolher(const [IdiomaIdentificado('la', 0.95)]), isNull);
  });

  test('uma variante regional usa o código base', () {
    expect(escolher(const [IdiomaIdentificado('pt-BR', 0.8)]), 'pt');
  });

  test('só as letras contam para o tamanho do texto', () {
    expect(decisor.textoSuficiente('Menu 12,50 €'), isFalse);
    expect(decisor.textoSuficiente('Sopa de legumes da casa nova'), isTrue);
    // Escritas sem espaço também contam: 20 kanji/kana.
    expect(decisor.textoSuficiente('本日のおすすめ料理は季節の野菜を使った煮物です'), isTrue);
  });
}
