import 'package:test/test.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

FrameDeTexto _frame(List<String> textos) => FrameDeTexto(
  larguraBruta: 1280,
  alturaBruta: 960,
  rotacao: RotacaoDaImagem.graus90,
  blocos: [
    for (var i = 0; i < textos.length; i++)
      BlocoDeTexto(
        texto: textos[i],
        retangulo: Retangulo(10, 10 + i * 100.0, 300, 40),
      ),
  ],
);

/// Language ID de mentira: textos com "the" são inglês, com "le" são
/// francês, e o resto é indefinido.
List<IdiomaIdentificado> _idiomaPorPalavra(String texto) {
  final t = texto.toLowerCase();
  if (t.contains('the')) return const [IdiomaIdentificado('en', 0.9)];
  if (t.contains(' le ') || t.startsWith('le ')) {
    return const [IdiomaIdentificado('fr', 0.9)];
  }
  if (t.contains('pão')) return const [IdiomaIdentificado('pt', 0.9)];
  return const [IdiomaIdentificado(codigoIndefinido, 1)];
}

Future<void> _esperar() => Future<void>.delayed(Duration.zero);

void main() {
  late ServicoDeTraducaoFake servico;
  late CacheDeTraducoes cache;
  late TradutorAoVivo tradutor;
  late List<QuadroTraduzido> avisos;

  const longo = 'Soup of the day with fresh bread';

  setUp(() {
    servico = ServicoDeTraducaoFake(identificar: _idiomaPorPalavra);
    cache = CacheDeTraducoes();
    avisos = [];
    tradutor = TradutorAoVivo(
      servico: servico,
      cache: cache,
      aoMudar: avisos.add,
    );
  });

  Future<void> processar(List<String> textos, {int vezes = 1}) async {
    for (var i = 0; i < vezes; i++) {
      tradutor.processar(_frame(textos));
      await _esperar();
    }
  }

  test('só traduz depois que o bloco fica estável', () async {
    await processar([longo], vezes: 2);
    expect(servico.textosTraduzidos, isEmpty);
    expect(
      tradutor.quadro.blocos.single.situacao,
      SituacaoDaTraducao.aguardandoEstabilidade,
    );

    await processar([longo]);

    final bloco = tradutor.quadro.blocos.single;
    expect(bloco.situacao, SituacaoDaTraducao.traduzido);
    expect(bloco.idiomaDeOrigem, 'en');
    expect(bloco.traducao, '[en→pt] $longo');
  });

  test('o mesmo texto não vai duas vezes para o nativo', () async {
    await processar([longo], vezes: 10);

    expect(servico.textosTraduzidos, [longo]);
    expect(servico.textosIdentificados, [longo]);
  });

  test('um texto do cache não chama o tradutor', () async {
    cache.guardar(longo, 'Sopa do dia', origem: 'en', destino: 'pt');

    await processar([longo], vezes: 3);

    expect(servico.textosTraduzidos, isEmpty);
    expect(tradutor.quadro.blocos.single.traducao, 'Sopa do dia');
  });

  test('o texto no idioma de destino não é traduzido', () async {
    await processar(['Pão de queijo quentinho da casa'], vezes: 3);

    expect(servico.textosTraduzidos, isEmpty);
    expect(
      tradutor.quadro.blocos.single.situacao,
      SituacaoDaTraducao.mesmoIdioma,
    );
  });

  test('um idioma indefinido não é traduzido', () async {
    await processar(['xyzw qwrt plmk zzzz bbbb'], vezes: 3);

    expect(servico.textosTraduzidos, isEmpty);
    expect(
      tradutor.quadro.blocos.single.situacao,
      SituacaoDaTraducao.idiomaIndefinido,
    );
  });

  test('um bloco curto usa o idioma do frame', () async {
    // "Menu" sozinho é indefinido; o frame tem uma frase em inglês.
    await processar(['Menu', longo], vezes: 3);

    final menu = tradutor.quadro.blocos.firstWhere(
      (b) => b.bloco.texto == 'Menu',
    );
    expect(menu.idiomaDeOrigem, 'en');
    expect(menu.traducao, '[en→pt] Menu');
    expect(servico.textosIdentificados, contains('Menu $longo'));
  });

  test('no máximo 2 traduções ao mesmo tempo', () async {
    servico.segurarTraducoes = true;
    final textos = [for (var i = 0; i < 5; i++) 'The dish number $i is good'];

    await processar(textos, vezes: 3);
    expect(servico.emAndamento, 2);

    while (servico.emAndamento > 0) {
      servico.liberarTraducoes();
      await _esperar();
      await _esperar();
    }

    expect(servico.maximoEmAndamento, 2);
    expect(tradutor.quadro.traduzidos, 5);
  });

  test('os pedidos dos blocos que sumiram saem da fila', () async {
    servico.segurarTraducoes = true;
    final textos = [for (var i = 0; i < 5; i++) 'The dish number $i is good'];
    await processar(textos, vezes: 3);

    // Os 5 blocos somem por mais de 4 frames.
    await processar(const [], vezes: 5);
    servico.liberarTraducoes();
    await _esperar();
    await _esperar();

    // Só os 2 que já rodavam chegaram ao nativo.
    expect(servico.textosTraduzidos, hasLength(2));
    expect(tradutor.quadro.blocos, isEmpty);
    // O resultado deles foi para o cache, para o caso de o texto voltar.
    expect(cache.length, 2);
  });

  test('sem o modelo, avisa e não traduz até o download', () async {
    servico.baixados = {'pt'};

    await processar([longo], vezes: 3);

    expect(servico.textosTraduzidos, isEmpty);
    expect(
      tradutor.quadro.blocos.single.situacao,
      SituacaoDaTraducao.faltaModelo,
    );
    expect(tradutor.quadro.origensSemModelo, {'en'});

    final download = tradutor.baixarModelos(permitirDadosMoveis: false);
    expect(tradutor.quadro.baixandoModelos, isTrue);
    await download;
    await _esperar();

    expect(servico.downloads.single, (
      origem: 'en',
      destino: 'pt',
      permitirDadosMoveis: false,
    ));
    expect(tradutor.quadro.baixandoModelos, isFalse);
    expect(tradutor.quadro.origensSemModelo, isEmpty);
    expect(
      tradutor.quadro.blocos.single.situacao,
      SituacaoDaTraducao.traduzido,
    );
  });

  test('um erro no download aparece no quadro', () async {
    servico
      ..baixados = {'pt'}
      ..erroNoDownload = Exception('sem rede');
    await processar([longo], vezes: 3);

    await tradutor.baixarModelos(permitirDadosMoveis: true);
    await _esperar();

    expect(tradutor.quadro.erroDoDownload, contains('sem rede'));
    expect(tradutor.quadro.origensSemModelo, {'en'});
    expect(servico.downloads.single.permitirDadosMoveis, isTrue);
  });

  test('trocar o destino traduz de novo, e voltar usa o cache', () async {
    await processar([longo], vezes: 3);

    tradutor.mudarDestino('es');
    await _esperar();
    expect(tradutor.quadro.blocos.single.traducao, '[en→es] $longo');

    tradutor.mudarDestino('pt');
    await _esperar();
    expect(tradutor.quadro.blocos.single.traducao, '[en→pt] $longo');
    expect(servico.textosTraduzidos, [longo, longo]);
  });

  test('uma falha do nativo marca o bloco', () async {
    servico.erroNaTraducao = Exception('falhou');

    await processar([longo], vezes: 3);

    expect(tradutor.quadro.blocos.single.situacao, SituacaoDaTraducao.falhou);
  });

  test(
    'congelar traduz até os blocos que ainda não ficaram estáveis',
    () async {
      await processar([longo]);

      tradutor.congelar();
      await _esperar();

      expect(tradutor.quadro.blocos.single.traducao, '[en→pt] $longo');
    },
  );

  test('o texto que muda mantém a tradução antiga até a nova chegar', () async {
    await processar([longo], vezes: 3);
    servico.segurarTraducoes = true;

    await processar(['Soup of the day with fresh breads']);

    final bloco = tradutor.quadro.blocos.single;
    expect(bloco.situacao, SituacaoDaTraducao.pendente);
    expect(bloco.traducao, '[en→pt] $longo');

    servico.liberarTraducoes();
    await _esperar();
    expect(
      tradutor.quadro.blocos.single.traducao,
      '[en→pt] Soup of the day with fresh breads',
    );
  });

  test('depois de descartar, não avisa mais', () async {
    await processar([longo], vezes: 2);
    final antes = avisos.length;

    tradutor
      ..descartar()
      ..processar(_frame([longo]));
    await _esperar();

    expect(avisos.length, antes);
    expect(servico.textosTraduzidos, isEmpty);
  });
}
