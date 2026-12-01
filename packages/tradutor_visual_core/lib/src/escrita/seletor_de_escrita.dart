import '../texto/fonte_de_frames.dart';
import 'escrita.dart';

final _latina = RegExp(r'\p{Script=Latin}', unicode: true);
final _han = RegExp(r'\p{Script=Han}', unicode: true);
final _kana = RegExp(
  r'[\p{Script=Hiragana}\p{Script=Katakana}]',
  unicode: true,
);
final _hangul = RegExp(r'\p{Script=Hangul}', unicode: true);

/// Quantas letras de cada escrita um texto tem.
///
/// Decisão: a escrita sai das **faixas do Unicode**, e não do Language ID.
/// - O Language ID erra muito com textos curtos de OCR, como uma placa com
///   3 caracteres.
/// - A faixa do Unicode é exata e barata: o hangul só existe no coreano, e o
///   hiragana e o katakana só existem no japonês.
/// - O Language ID continua a escolher o idioma da tradução
///   (`DecisorDeIdioma`). A escrita só escolhe o modelo do OCR.
final class ContagemDeEscrita {
  const ContagemDeEscrita({
    this.latinas = 0,
    this.han = 0,
    this.kana = 0,
    this.hangul = 0,
  });

  factory ContagemDeEscrita.de(String texto) => ContagemDeEscrita(
    latinas: _latina.allMatches(texto).length,
    han: _han.allMatches(texto).length,
    kana: _kana.allMatches(texto).length,
    hangul: _hangul.allMatches(texto).length,
  );

  final int latinas;
  final int han;
  final int kana;
  final int hangul;

  /// Quanto um caractere CJK vale em letras latinas.
  ///
  /// Um ideograma ou uma sílaba hangul carrega mais informação que uma
  /// letra: "東京" tem 2 caracteres, "Tokyo" tem 5 letras. Sem o peso, um
  /// cardápio chinês com uma palavra em inglês pareceria latino.
  static const pesoCjk = 3;

  int get cjk => han + kana + hangul;

  /// O tamanho do texto em "letras latinas equivalentes".
  int get peso => latinas + cjk * pesoCjk;

  /// A escrita com mais peso, ou `null` quando o texto tem menos de
  /// [minimo] de [peso].
  ///
  /// Regras, na ordem:
  /// 1. O latino ganha quando pesa mais que o CJK.
  /// 2. O hangul ganha quando é a maior parte do CJK.
  /// 3. O japonês ganha com pelo menos 10% de kana no CJK. Um texto japonês
  ///    quase sempre tem kana; o chinês nunca tem. O limite de 10% (e não
  ///    "1 kana") evita a troca por 1 erro do OCR.
  /// 4. O resto é chinês (só ideogramas).
  Escrita? predominante({int minimo = 4}) {
    if (peso < minimo) return null;
    if (latinas > cjk * pesoCjk) return Escrita.latina;
    if (hangul * 2 > cjk) return Escrita.coreana;
    if (kana * 10 >= han + kana && kana > 0) return Escrita.japonesa;
    if (han > 0) return Escrita.chinesa;
    return Escrita.latina;
  }

  @override
  String toString() =>
      'ContagemDeEscrita(latinas: $latinas, han: $han, kana: $kana, '
      'hangul: $hangul)';
}

/// A escolha do usuário: automática ou uma escrita fixa.
sealed class ModoDeEscrita {
  const ModoDeEscrita();
}

/// O seletor escolhe a escrita pelo texto, com sondagem e histerese.
final class EscritaAutomatica extends ModoDeEscrita {
  const EscritaAutomatica();

  @override
  bool operator ==(Object other) => other is EscritaAutomatica;

  @override
  int get hashCode => 0;
}

/// O usuário fixou a escrita. Sem sondagem: útil quando o modo automático
/// erra, por exemplo num texto curto demais para a contagem do Unicode.
final class EscritaFixa extends ModoDeEscrita {
  const EscritaFixa(this.escrita);

  final Escrita escrita;

  @override
  bool operator ==(Object other) =>
      other is EscritaFixa && other.escrita == escrita;

  @override
  int get hashCode => escrita.hashCode;
}

/// O que o seletor decidiu depois de um frame.
final class DecisaoDeEscrita {
  const DecisaoDeEscrita({
    required this.atual,
    required this.pedida,
    required this.usarFrame,
    required this.motivo,
  });

  /// A escrita da tela: os blocos deste modelo vão para a tradução.
  final Escrita atual;

  /// A escrita que o Kotlin deve usar no próximo frame. É diferente de
  /// [atual] durante uma sondagem.
  final Escrita pedida;

  /// `false` para um frame de sondagem ou de um modelo antigo. A tradução
  /// ignora esses frames: o texto deles não é o texto da tela.
  final bool usarFrame;

  /// Uma frase curta para o painel de depuração.
  final String motivo;
}

/// Escolhe o modelo do OCR pelo texto que a câmera vê.
///
/// O problema: o reconhecedor latino não lê ideogramas. Diante de um
/// cardápio chinês, ele devolve quase nada, e o texto latino não diz qual
/// escrita a placa tem. Por isso, o seletor **sonda**: quando o modelo
/// latino lê pouco texto por alguns frames seguidos, ele pede 1 frame a um
/// modelo CJK. Se esse frame tiver texto CJK, a escrita troca.
///
/// Em sentido contrário, um modelo CJK também lê o alfabeto latino. Então o
/// texto dele mostra quando a câmera voltou para uma placa latina, e a
/// escrita volta para a latina, o modelo mais rápido e mais preciso para o
/// latino.
///
/// Histerese: a escrita só troca depois de [framesParaTrocar] frames
/// seguidos com outra escrita. Um frame com um erro do OCR não troca o
/// modelo, e o texto da tela não pisca.
///
/// É Dart puro, sem relógio: conta frames, e os testes simulam frames.
final class SeletorDeEscrita {
  SeletorDeEscrita({
    ModoDeEscrita modo = const EscritaAutomatica(),
    this.framesParaTrocar = 3,
    this.framesAntesDaSondagem = 8,
    this.pesoMinimo = 4,
  }) : _modo = modo,
       _atual = switch (modo) {
         EscritaFixa(:final escrita) => escrita,
         EscritaAutomatica() => Escrita.latina,
       };

  final int framesParaTrocar;

  /// Quantos frames "pobres" do modelo latino disparam uma sondagem.
  final int framesAntesDaSondagem;

  /// O texto com menos peso que isto é "pobre" (veja [ContagemDeEscrita]).
  final int pesoMinimo;

  /// A ordem da sondagem. O japonês vem antes do chinês: o modelo japonês lê
  /// ideogramas e kana, e o chinês não lê kana. Um texto só com ideogramas
  /// também aparece no modelo japonês e troca para o chinês pela
  /// [ContagemDeEscrita.predominante].
  static const ordemDaSondagem = [
    Escrita.japonesa,
    Escrita.chinesa,
    Escrita.coreana,
  ];

  ModoDeEscrita _modo;
  Escrita _atual;
  Escrita? _sondando;
  int _discordantes = 0;
  Escrita? _candidata;
  int _pobres = 0;
  int _proximaSondagem = 0;

  ModoDeEscrita get modo => _modo;
  Escrita get atual => _atual;
  Escrita get pedida => _sondando ?? _atual;

  /// Troca o modo. Uma escrita fixa vale na hora.
  DecisaoDeEscrita mudarModo(ModoDeEscrita modo) {
    _modo = modo;
    _zerar();
    if (modo case EscritaFixa(:final escrita)) _atual = escrita;
    return _decisao(usarFrame: false, motivo: 'modo mudou');
  }

  DecisaoDeEscrita processar(FrameDeTexto frame) {
    if (_modo is EscritaFixa) {
      return _decisao(
        usarFrame: frame.escrita == _atual,
        motivo: 'escrita escolhida pelo usuário',
      );
    }
    final sondando = _sondando;
    if (sondando != null && frame.escrita == sondando) {
      return _resultadoDaSondagem(frame);
    }
    // Um frame de outro modelo: chegou depois da troca, ou é a resposta de
    // uma sondagem antiga. O texto dele não vale para a escrita atual.
    if (frame.escrita != _atual) {
      return _decisao(usarFrame: false, motivo: 'frame de outro modelo');
    }

    final contagem = _contar(frame);
    final escrita = contagem.predominante(minimo: pesoMinimo);
    if (escrita != null && escrita != _atual) {
      _discordantes = escrita == _candidata ? _discordantes + 1 : 1;
      _candidata = escrita;
      if (_discordantes >= framesParaTrocar) {
        _trocarPara(escrita);
        return _decisao(
          usarFrame: false,
          motivo: '$framesParaTrocar frames com a escrita ${escrita.nome}',
        );
      }
    } else {
      _discordantes = 0;
      _candidata = null;
    }

    if (_atual == Escrita.latina && contagem.peso < pesoMinimo) {
      _pobres++;
      if (_pobres >= framesAntesDaSondagem) {
        _pobres = 0;
        final proxima =
            ordemDaSondagem[_proximaSondagem % ordemDaSondagem.length];
        _proximaSondagem++;
        _sondando = proxima;
        return _decisao(
          usarFrame: true,
          motivo: 'pouco texto latino: sondando a escrita ${proxima.nome}',
        );
      }
    } else {
      _pobres = 0;
    }
    return _decisao(usarFrame: true, motivo: 'escrita ${_atual.nome} mantida');
  }

  DecisaoDeEscrita _resultadoDaSondagem(FrameDeTexto frame) {
    final sondada = _sondando!;
    _sondando = null;
    final escrita = _contar(frame).predominante(minimo: pesoMinimo);
    if (escrita != null && escrita.cjk) {
      // Uma troca só com 1 frame (sem a histerese): a sondagem só acontece
      // depois de vários frames latinos pobres, e o modelo CJK achou texto
      // CJK de verdade. Esperar mais frames atrasaria a primeira tradução.
      _trocarPara(escrita);
      return _decisao(
        usarFrame: false,
        motivo: 'a sondagem ${sondada.nome} achou a escrita ${escrita.nome}',
      );
    }
    return _decisao(
      usarFrame: false,
      motivo: 'a sondagem ${sondada.nome} não achou texto dela',
    );
  }

  void _trocarPara(Escrita escrita) {
    _atual = escrita;
    _zerar();
  }

  void _zerar() {
    _sondando = null;
    _discordantes = 0;
    _candidata = null;
    _pobres = 0;
  }

  static ContagemDeEscrita _contar(FrameDeTexto frame) =>
      ContagemDeEscrita.de(frame.blocos.map((b) => b.texto).join(' '));

  DecisaoDeEscrita _decisao({
    required bool usarFrame,
    required String motivo,
  }) => DecisaoDeEscrita(
    atual: _atual,
    pedida: pedida,
    usarFrame: usarFrame,
    motivo: motivo,
  );
}
