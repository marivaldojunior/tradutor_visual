import 'package:test/test.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

FrameDeTexto frame(String texto, [Escrita escrita = Escrita.latina]) =>
    FrameDeTexto(
      larguraBruta: 640,
      alturaBruta: 480,
      escrita: escrita,
      blocos: [
        if (texto.isNotEmpty)
          BlocoDeTexto(texto: texto, retangulo: const Retangulo(0, 0, 10, 10)),
      ],
    );

void main() {
  group('ContagemDeEscrita', () {
    Escrita? escrita(String texto) =>
        ContagemDeEscrita.de(texto).predominante();

    test('reconhece cada escrita pelas faixas do Unicode', () {
      expect(escrita('Menu do dia'), Escrita.latina);
      expect(escrita('牛肉面 招牌'), Escrita.chinesa);
      expect(escrita('ラーメン 東京'), Escrita.japonesa);
      expect(escrita('불고기 비빔밥'), Escrita.coreana);
    });

    test('japonês com poucos kana entre muitos kanji continua japonês', () {
      // 1 kana em 9 caracteres: mais de 10%.
      expect(escrita('東京都新宿区西新宿の'), Escrita.japonesa);
    });

    test('um caractere CJK pesa como 3 letras', () {
      // "牛肉面" (3 × 3 = 9) pesa mais que "Beef" (4).
      expect(escrita('牛肉面 Beef'), Escrita.chinesa);
      // "Beef noodles soup" (15) pesa mais que "面" (3).
      expect(escrita('面 Beef noodles soup'), Escrita.latina);
    });

    test('texto curto demais não decide', () {
      expect(escrita('Ok'), isNull);
      expect(escrita('12,50 €'), isNull);
    });
  });

  group('SeletorDeEscrita automático', () {
    late SeletorDeEscrita seletor;

    setUp(
      () => seletor = SeletorDeEscrita(
        framesAntesDaSondagem: 3,
        framesParaTrocar: 2,
      ),
    );

    test('começa no latino e mantém com texto latino', () {
      final d = seletor.processar(frame('Cardápio do dia'));
      expect(d.atual, Escrita.latina);
      expect(d.pedida, Escrita.latina);
      expect(d.usarFrame, isTrue);
    });

    test('pouco texto latino dispara a sondagem, que troca para o CJK', () {
      seletor.processar(frame(''));
      seletor.processar(frame('a'));
      final pedido = seletor.processar(frame(''));
      expect(pedido.pedida, Escrita.japonesa, reason: 'a 1ª sondagem');
      expect(pedido.atual, Escrita.latina);

      // O modelo japonês lê só ideogramas: a escrita vai para o chinês.
      final d = seletor.processar(frame('牛肉面 招牌菜', Escrita.japonesa));
      expect(d.atual, Escrita.chinesa);
      expect(d.pedida, Escrita.chinesa);
      expect(d.usarFrame, isFalse, reason: 'o frame da sondagem não vai');
    });

    test('uma sondagem sem texto CJK volta ao latino e roda a ordem', () {
      for (var i = 0; i < 3; i++) {
        seletor.processar(frame(''));
      }
      final d = seletor.processar(frame('', Escrita.japonesa));
      expect(d.atual, Escrita.latina);
      expect(d.pedida, Escrita.latina);

      for (var i = 0; i < 3; i++) {
        seletor.processar(frame(''));
      }
      expect(seletor.pedida, Escrita.chinesa, reason: 'a 2ª sondagem');
    });

    test('no CJK, texto latino seguido volta para o latino', () {
      seletor.mudarModo(const EscritaFixa(Escrita.coreana));
      seletor.mudarModo(const EscritaAutomatica());
      // A escrita fixa deixou o seletor no coreano.
      expect(seletor.atual, Escrita.coreana);

      final primeiro = seletor.processar(
        frame('Open daily 9am', Escrita.coreana),
      );
      expect(primeiro.atual, Escrita.coreana, reason: 'histerese');
      final segundo = seletor.processar(
        frame('Open daily 9am', Escrita.coreana),
      );
      expect(segundo.atual, Escrita.latina);
      expect(segundo.pedida, Escrita.latina);
    });

    test('um frame errado no meio zera a histerese', () {
      seletor.mudarModo(const EscritaFixa(Escrita.chinesa));
      seletor.mudarModo(const EscritaAutomatica());
      seletor.processar(frame('Open daily', Escrita.chinesa));
      seletor.processar(frame('牛肉面 招牌菜', Escrita.chinesa));
      final d = seletor.processar(frame('Open daily', Escrita.chinesa));
      expect(d.atual, Escrita.chinesa);
    });

    test('um frame atrasado de outro modelo é ignorado', () {
      final d = seletor.processar(frame('牛肉面 招牌菜', Escrita.coreana));
      expect(d.usarFrame, isFalse);
      expect(d.atual, Escrita.latina);
    });
  });

  test('a escrita fixa não troca, e só usa os frames do próprio modelo', () {
    final seletor = SeletorDeEscrita(modo: const EscritaFixa(Escrita.japonesa));
    for (var i = 0; i < 20; i++) {
      seletor.processar(frame('', Escrita.japonesa));
    }
    expect(seletor.pedida, Escrita.japonesa);
    expect(
      seletor.processar(frame('Menu do dia', Escrita.japonesa)).usarFrame,
      isTrue,
    );
    expect(seletor.processar(frame('Menu do dia')).usarFrame, isFalse);
  });

  test('o decisor de idioma dá peso ao CJK', () {
    const decisor = DecisorDeIdioma();
    expect(decisor.textoSuficiente('牛肉面招牌'), isFalse);
    expect(decisor.textoSuficiente('牛肉面招牌菜很好吃'), isTrue);
    expect(decisor.textoSuficiente('menu'), isFalse);
  });
}
