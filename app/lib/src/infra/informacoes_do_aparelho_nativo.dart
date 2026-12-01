import 'package:tradutor_visual_core/tradutor_visual_core.dart';
import 'package:tradutor_visual_native/tradutor_visual_native.dart';

/// A rede e o espaço livre, lidos do Kotlin (Fase 5).
///
/// Os 2 valores são lidos juntos, na hora da decisão, e nunca guardados: a
/// rede muda quando a pessoa sai do Wi-Fi, e o espaço muda com outros apps.
final class InformacoesDoAparelhoNativo implements InformacoesDoAparelho {
  InformacoesDoAparelhoNativo({PlataformaNativa? plataforma})
    : _plataforma = plataforma ?? PlataformaNativa();

  final PlataformaNativa _plataforma;

  @override
  Future<EstadoDoAparelho> estado() async {
    final (rede, espaco) = await (
      _plataforma.redeAtual(),
      _plataforma.espacoLivreEmBytes(),
    ).wait;
    return EstadoDoAparelho(
      rede: converterRede(rede),
      espacoLivreBytes: espaco,
    );
  }

  static TipoDeRede converterRede(TipoDeRedeMsg msg) => switch (msg) {
    TipoDeRedeMsg.wifi => TipoDeRede.wifi,
    TipoDeRedeMsg.dadosMoveis => TipoDeRede.dadosMoveis,
    TipoDeRedeMsg.outra => TipoDeRede.outra,
    TipoDeRedeMsg.nenhuma => TipoDeRede.nenhuma,
  };
}
