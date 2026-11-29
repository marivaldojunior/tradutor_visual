import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

import '../../providers.dart';

/// O que o usuário escolheu na tela do OCR.
final class ConfiguracaoDaCamera {
  const ConfiguracaoDaCamera({
    this.lente = LenteDaCamera.traseira,
    this.modoDeEscala = ModoDeEscala.preencherCentro,
    this.depuracao = false,
  });

  /// A lente pedida. O espelho do overlay **não** usa este valor: ele usa a
  /// lente de cada frame (veja `ConversorDeCoordenadas.paraFrame`).
  final LenteDaCamera lente;

  /// O modo do preview nativo. O overlay usa o mesmo valor na conta, porque
  /// o preview não informa o próprio modo.
  final ModoDeEscala modoDeEscala;

  /// Liga a grade, os cantos e o painel com os números da câmera.
  final bool depuracao;

  ConfiguracaoDaCamera copyWith({
    LenteDaCamera? lente,
    ModoDeEscala? modoDeEscala,
    bool? depuracao,
  }) => ConfiguracaoDaCamera(
    lente: lente ?? this.lente,
    modoDeEscala: modoDeEscala ?? this.modoDeEscala,
    depuracao: depuracao ?? this.depuracao,
  );
}

/// Guarda a configuração e manda as mudanças para a câmera nativa.
///
/// O estado muda antes do comando nativo terminar: o botão responde na hora,
/// e a câmera troca de lente cerca de 1 s depois.
class ConfiguracaoDaCameraNotifier extends Notifier<ConfiguracaoDaCamera> {
  @override
  ConfiguracaoDaCamera build() => const ConfiguracaoDaCamera();

  ControleDaCamera get _controle => ref.read(controleDaCameraProvider);

  /// Manda o estado atual para o nativo. O Kotlin guarda a lente e o modo
  /// entre as telas, mas um hot restart zera só o Dart. A tela chama este
  /// método ao abrir, para os 2 lados começarem iguais.
  Future<void> sincronizar() async {
    await _controle.usarLente(state.lente);
    await _controle.usarModoDeEscala(state.modoDeEscala);
  }

  Future<void> alternarLente() {
    state = state.copyWith(
      lente: state.lente == LenteDaCamera.traseira
          ? LenteDaCamera.frontal
          : LenteDaCamera.traseira,
    );
    return _controle.usarLente(state.lente);
  }

  Future<void> alternarModoDeEscala() {
    state = state.copyWith(
      modoDeEscala: state.modoDeEscala == ModoDeEscala.preencherCentro
          ? ModoDeEscala.ajustarCentro
          : ModoDeEscala.preencherCentro,
    );
    return _controle.usarModoDeEscala(state.modoDeEscala);
  }

  void alternarDepuracao() {
    state = state.copyWith(depuracao: !state.depuracao);
  }
}

/// Sem `autoDispose`: a escolha continua ao sair e voltar para a tela, igual
/// ao estado que o Kotlin guarda.
final configuracaoDaCameraProvider =
    NotifierProvider<ConfiguracaoDaCameraNotifier, ConfiguracaoDaCamera>(
      ConfiguracaoDaCameraNotifier.new,
    );
