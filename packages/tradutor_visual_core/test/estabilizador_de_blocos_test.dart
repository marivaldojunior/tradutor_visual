import 'package:test/test.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

FrameDeTexto _frame(
  List<BlocoDeTexto> blocos, {
  RotacaoDaImagem rotacao = RotacaoDaImagem.graus90,
  LenteDaCamera lente = LenteDaCamera.traseira,
}) => FrameDeTexto(
  larguraBruta: 1280,
  alturaBruta: 960,
  rotacao: rotacao,
  lente: lente,
  blocos: blocos,
);

BlocoDeTexto _bloco(String texto, double x, double y) =>
    BlocoDeTexto(texto: texto, retangulo: Retangulo(x, y, 200, 40));

void main() {
  group('Retangulo', () {
    test('iou vale 1 para caixas iguais e 0 sem sobreposição', () {
      const a = Retangulo(0, 0, 10, 10);

      expect(a.iou(a), 1);
      expect(a.iou(const Retangulo(20, 0, 10, 10)), 0);
    });

    test('iou de 2 caixas com metade em comum é 1/3', () {
      const a = Retangulo(0, 0, 10, 10);
      const b = Retangulo(5, 0, 10, 10);

      expect(a.iou(b), closeTo(1 / 3, 1e-9));
    });

    test('interpolar fica entre as 2 caixas', () {
      const a = Retangulo(0, 0, 10, 10);
      const b = Retangulo(10, 20, 30, 10);

      expect(a.interpolar(b, 0.5), const Retangulo(5, 10, 20, 10));
    });
  });

  group('similaridadeDeTexto', () {
    test('erros de OCR de uma letra ficam perto de 1', () {
      expect(
        similaridadeDeTexto('Café 5,00', 'Cafe 5.00'),
        closeTo(0.78, 0.01),
      );
      expect(similaridadeDeTexto('MENU', 'menu'), 1);
      expect(similaridadeDeTexto('Prato\ndo dia', 'Prato do dia'), 1);
    });

    test('textos diferentes ficam perto de 0', () {
      expect(similaridadeDeTexto('Sopa', 'Bolo de chocolate'), lessThan(0.3));
    });
  });

  group('EstabilizadorDeBlocos', () {
    late EstabilizadorDeBlocos estabilizador;

    setUp(() => estabilizador = EstabilizadorDeBlocos());

    test('um bloco só fica estável depois de 3 frames', () {
      final cafe = _bloco('Café', 10, 10);

      expect(estabilizador.atualizar(_frame([cafe])).single.estavel, isFalse);
      expect(estabilizador.atualizar(_frame([cafe])).single.estavel, isFalse);
      final terceiro = estabilizador.atualizar(_frame([cafe])).single;

      expect(terceiro.estavel, isTrue);
      expect(terceiro.quadrosVistos, 3);
    });

    test('o tremor da caixa e uma letra trocada mantêm o id', () {
      final primeiro = estabilizador
          .atualizar(_frame([_bloco('Café 5,00', 10, 10)]))
          .single;
      final segundo = estabilizador
          .atualizar(_frame([_bloco('Cafe 5,00', 16, 13)]))
          .single;

      expect(segundo.id, primeiro.id);
      expect(segundo.bloco.texto, 'Cafe 5,00');
      // Suavização 0,5: a caixa anda metade do caminho.
      expect(segundo.bloco.retangulo, const Retangulo(13, 11.5, 200, 40));
    });

    test('2 blocos vizinhos não trocam de id', () {
      final antes = estabilizador.atualizar(
        _frame([_bloco('Sopa do dia', 10, 10), _bloco('Salada verde', 10, 40)]),
      );
      final depois = estabilizador.atualizar(
        _frame([_bloco('Salada verde', 10, 42), _bloco('Sopa do dia', 10, 12)]),
      );

      int idDe(List<BlocoRastreado> lista, String texto) =>
          lista.firstWhere((b) => b.bloco.texto == texto).id;
      expect(idDe(depois, 'Sopa do dia'), idDe(antes, 'Sopa do dia'));
      expect(idDe(depois, 'Salada verde'), idDe(antes, 'Salada verde'));
    });

    test('outro texto no mesmo lugar é outro bloco', () {
      final antes = estabilizador
          .atualizar(_frame([_bloco('Sopa', 10, 10)]))
          .single;
      final depois = estabilizador.atualizar(
        _frame([_bloco('Bolo de chocolate', 10, 10)]),
      );

      final novo = depois.firstWhere((b) => b.presente);
      expect(novo.id, isNot(antes.id));
      expect(depois.firstWhere((b) => !b.presente).id, antes.id);
    });

    test('o mesmo texto que andou rápido continua o mesmo bloco', () {
      final antes = estabilizador
          .atualizar(_frame([_bloco('Bahnhofstraße', 0, 0)]))
          .single;
      // IoU pequeno (a caixa andou 180 px), texto igual.
      final depois = estabilizador
          .atualizar(_frame([_bloco('Bahnhofstraße', 180, 0)]))
          .single;

      expect(depois.id, antes.id);
    });

    test('um bloco que some fica por 4 frames e depois sai', () {
      final cafe = _bloco('Café', 10, 10);
      for (var i = 0; i < 3; i++) {
        estabilizador.atualizar(_frame([cafe]));
      }

      for (var ausente = 1; ausente <= 4; ausente++) {
        final bloco = estabilizador.atualizar(_frame([])).single;
        expect(bloco.quadrosAusente, ausente);
        expect(bloco.estavel, isTrue);
      }
      expect(estabilizador.atualizar(_frame([])), isEmpty);
    });

    test('um bloco que volta dentro da tolerância mantém o id', () {
      final cafe = _bloco('Café', 10, 10);
      final id = estabilizador.atualizar(_frame([cafe])).single.id;
      estabilizador.atualizar(_frame([]));

      final voltou = estabilizador.atualizar(_frame([cafe])).single;
      expect(voltou.id, id);
      expect(voltou.presente, isTrue);
      expect(voltou.quadrosVistos, 2);
    });

    test('a rotação nova recomeça a lista, mesmo com o mesmo tamanho', () {
      final cafe = _bloco('Café', 10, 10);
      final id = estabilizador
          .atualizar(_frame([cafe], rotacao: RotacaoDaImagem.graus0))
          .single
          .id;

      final depois = estabilizador.atualizar(
        _frame([cafe], rotacao: RotacaoDaImagem.graus180),
      );

      expect(depois.single.id, isNot(id));
      expect(depois.single.quadrosVistos, 1);
    });

    test('a troca de lente recomeça a lista', () {
      final cafe = _bloco('Café', 10, 10);
      estabilizador.atualizar(_frame([cafe]));

      final depois = estabilizador.atualizar(
        _frame([cafe], lente: LenteDaCamera.frontal),
      );

      expect(depois.single.quadrosVistos, 1);
    });

    test('estabilizarTodos marca os blocos novos como estáveis', () {
      estabilizador.atualizar(_frame([_bloco('Café', 10, 10)]));

      expect(estabilizador.estabilizarTodos().single.estavel, isTrue);
    });

    test('a lista sai na ordem de leitura (de cima para baixo)', () {
      final lista = estabilizador.atualizar(
        _frame([_bloco('baixo', 0, 300), _bloco('cima', 0, 10)]),
      );

      expect(lista.map((b) => b.bloco.texto), ['cima', 'baixo']);
    });
  });
}
