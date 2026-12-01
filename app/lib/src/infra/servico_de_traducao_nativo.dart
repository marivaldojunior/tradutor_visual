import 'package:tradutor_visual_core/tradutor_visual_core.dart';
import 'package:tradutor_visual_native/tradutor_visual_native.dart';

/// Adaptador entre o plugin e a interface `ServicoDeTraducao` do `_core`.
///
/// Só converte os tipos do Pigeon. O limite de confiança, o cache, a fila e
/// a regra do download ficam no `_core` (veja o `docs/adr/0003`).
final class ServicoDeTraducaoNativo implements ServicoDeTraducao {
  ServicoDeTraducaoNativo({TraducaoNativa? nativa})
    : _nativa = nativa ?? TraducaoNativa();

  final TraducaoNativa _nativa;

  @override
  Future<List<IdiomaIdentificado>> identificarIdiomas(String texto) async =>
      converter(await _nativa.identificarIdiomas(texto));

  /// Público para os testes do adaptador.
  static List<IdiomaIdentificado> converter(List<IdiomaIdentificadoMsg> msgs) =>
      [for (final m in msgs) IdiomaIdentificado(m.codigo, m.confianca)];

  @override
  Future<Set<String>> idiomasDeTraducao() async =>
      (await _nativa.idiomasDeTraducao()).toSet();

  @override
  Future<bool> modeloBaixado(String idioma) => _nativa.modeloBaixado(idioma);

  @override
  Future<void> baixarModelos(
    String origem,
    String destino, {
    required bool permitirDadosMoveis,
  }) => _nativa.baixarModelos(
    origem,
    destino,
    permitirDadosMoveis: permitirDadosMoveis,
  );

  @override
  Future<String> traduzir(
    String texto, {
    required String origem,
    required String destino,
  }) => _nativa.traduzir(texto, origem, destino);

  @override
  Future<Set<String>> modelosBaixados() async =>
      (await _nativa.modelosBaixados()).toSet();

  @override
  Future<void> baixarModelo(
    String idioma, {
    required bool permitirDadosMoveis,
  }) => _nativa.baixarModelo(idioma, permitirDadosMoveis: permitirDadosMoveis);

  @override
  Future<void> apagarModelo(String idioma) => _nativa.apagarModelo(idioma);
}
