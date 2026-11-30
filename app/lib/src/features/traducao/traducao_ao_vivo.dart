import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

import '../../providers.dart';
import 'idioma_de_destino.dart';
import 'modo_de_escrita.dart';

/// O que a tela do tradutor mostra.
final class EstadoDaTraducaoAoVivo {
  const EstadoDaTraducaoAoVivo({
    required this.quadro,
    this.congelado = false,
    this.imagemCongelada,
    this.permitirDadosMoveis = false,
    this.escrita = Escrita.latina,
    this.motivoDaEscrita = '',
  });

  /// O último frame, os blocos traduzidos e o estado dos modelos.
  final QuadroTraduzido quadro;

  /// No modo "congelar", a análise para e a tela mostra o último quadro.
  final bool congelado;

  /// A imagem do preview no momento de congelar (JPEG). É nula enquanto o
  /// nativo copia a imagem, ou se o preview ainda não tinha imagem.
  final Uint8List? imagemCongelada;

  /// O padrão é baixar os modelos só em Wi-Fi: cada um tem cerca de 30 MB.
  final bool permitirDadosMoveis;

  /// A escrita do modelo do OCR na tela (Fase 4).
  final Escrita escrita;

  /// Por que o seletor escolheu a [escrita]. Aparece na depuração.
  final String motivoDaEscrita;

  EstadoDaTraducaoAoVivo _com({
    QuadroTraduzido? quadro,
    bool? congelado,
    bool? permitirDadosMoveis,
    Escrita? escrita,
    String? motivoDaEscrita,
  }) => EstadoDaTraducaoAoVivo(
    quadro: quadro ?? this.quadro,
    congelado: congelado ?? this.congelado,
    imagemCongelada: imagemCongelada,
    permitirDadosMoveis: permitirDadosMoveis ?? this.permitirDadosMoveis,
    escrita: escrita ?? this.escrita,
    motivoDaEscrita: motivoDaEscrita ?? this.motivoDaEscrita,
  );

  EstadoDaTraducaoAoVivo _comImagem(Uint8List? imagem) =>
      EstadoDaTraducaoAoVivo(
        quadro: quadro,
        congelado: congelado,
        imagemCongelada: imagem,
        permitirDadosMoveis: permitirDadosMoveis,
        escrita: escrita,
        motivoDaEscrita: motivoDaEscrita,
      );
}

/// Liga os frames do OCR ao `TradutorAoVivo` do `_core` e cuida do modo
/// "congelar".
///
/// Com `autoDispose`: ao sair da tela, o estabilizador e a fila acabam, e a
/// análise volta se a tela estava congelada. O cache fica no
/// `cacheDeTraducoesProvider`, que continua vivo.
///
/// Por que assinar a fonte de frames direto, e não por um `StreamProvider`:
/// o Riverpod 3 só avisa quando o valor muda pelo `==`. O estabilizador
/// precisa de todos os frames, mesmo os iguais, para contar os frames.
class TraducaoAoVivoNotifier extends Notifier<EstadoDaTraducaoAoVivo> {
  late TradutorAoVivo _tradutor;
  bool _congelado = false;

  @override
  EstadoDaTraducaoAoVivo build() {
    final fonte = ref.watch(fonteDeFramesProvider);
    final tradutor = TradutorAoVivo(
      servico: ref.watch(servicoDeTraducaoProvider),
      cache: ref.watch(cacheDeTraducoesProvider),
      destino: ref.read(idiomaDeDestinoProvider),
      aoMudar: (quadro) {
        if (ref.mounted) state = state._com(quadro: quadro);
      },
    );
    _tradutor = tradutor;
    _congelado = false;

    // Fase 4: o seletor decide o modelo do OCR a cada frame. Ele fica no
    // mesmo listener da tradução, e não num provider separado: os 2 precisam
    // ver o frame na mesma ordem. Com 2 listeners, a tradução poderia
    // receber um frame de sondagem antes de o seletor marcar o frame.
    final seletor = SeletorDeEscrita(modo: ref.read(modoDeEscritaProvider));
    // O Kotlin guarda a escrita entre as telas (como a lente). Ao abrir, o
    // Dart manda a escrita de novo, para os 2 lados começarem iguais.
    var pedida = seletor.pedida;
    unawaited(fonte.usarEscrita(pedida));

    void aplicar(DecisaoDeEscrita decisao) {
      if (decisao.pedida != pedida) {
        pedida = decisao.pedida;
        unawaited(fonte.usarEscrita(pedida));
      }
      if (!ref.mounted) return;
      if (decisao.atual != state.escrita ||
          decisao.motivo != state.motivoDaEscrita) {
        state = state._com(
          escrita: decisao.atual,
          motivoDaEscrita: decisao.motivo,
        );
      }
    }

    final assinatura = fonte.frames.listen((frame) {
      if (_congelado) return;
      final decisao = seletor.processar(frame);
      aplicar(decisao);
      // O frame de sondagem e o frame atrasado de outro modelo não vão para
      // a tradução: o texto deles não é o texto da escrita da tela.
      if (decisao.usarFrame) tradutor.processar(frame);
    });
    ref
      ..listen(idiomaDeDestinoProvider, (_, destino) {
        tradutor.mudarDestino(destino);
      })
      ..listen(modoDeEscritaProvider, (_, modo) {
        aplicar(seletor.mudarModo(modo));
      })
      ..onDispose(() {
        unawaited(assinatura.cancel());
        tradutor.descartar();
        // A análise nativa continua pausada se a tela sair congelada.
        if (_congelado) unawaited(fonte.retomar());
      });

    return EstadoDaTraducaoAoVivo(
      quadro: tradutor.quadro,
      escrita: seletor.atual,
    );
  }

  /// Para a análise e mantém o último quadro na tela.
  ///
  /// Os blocos que ainda não ficaram estáveis também vão para a tradução: o
  /// usuário parou para ler tudo o que vê.
  Future<void> congelar() async {
    if (_congelado) return;
    _congelado = true;
    state = state._com(congelado: true);
    _tradutor.congelar();
    final fonte = ref.read(fonteDeFramesProvider);
    final controle = ref.read(controleDaCameraProvider);
    // A cópia começa antes da pausa: quanto antes, mais perto do último
    // frame analisado fica a imagem.
    final captura = controle.capturarPreview();
    await fonte.pausar();
    final imagem = await captura;
    if (ref.mounted && _congelado) state = state._comImagem(imagem);
  }

  /// Volta para a câmera ao vivo.
  Future<void> voltarAoVivo() async {
    if (!_congelado) return;
    _congelado = false;
    state = state._com(congelado: false)._comImagem(null);
    await ref.read(fonteDeFramesProvider).retomar();
  }

  void permitirDadosMoveis(bool permitir) =>
      state = state._com(permitirDadosMoveis: permitir);

  /// Baixa os modelos que faltam. O usuário pede pelo aviso da tela: o
  /// download nunca começa sozinho.
  Future<void> baixarModelos() =>
      _tradutor.baixarModelos(permitirDadosMoveis: state.permitirDadosMoveis);
}

final traducaoAoVivoProvider =
    NotifierProvider.autoDispose<
      TraducaoAoVivoNotifier,
      EstadoDaTraducaoAoVivo
    >(TraducaoAoVivoNotifier.new);
