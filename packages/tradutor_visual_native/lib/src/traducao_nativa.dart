import 'plataforma_api.g.dart' show IdiomaIdentificadoMsg, TraducaoHostApi;

/// Fachada sobre o Language ID e a tradução do ML Kit (código do Pigeon).
///
/// Ela só repassa as chamadas. As regras (limite de confiança, cache, fila,
/// quando baixar um modelo) ficam no `_core`, e o app liga as 2 partes com um
/// adaptador em `app/lib/src/infra`.
class TraducaoNativa {
  TraducaoNativa({TraducaoHostApi? api}) : _api = api ?? TraducaoHostApi();

  final TraducaoHostApi _api;

  Future<List<IdiomaIdentificadoMsg>> identificarIdiomas(String texto) =>
      _api.identificarIdiomas(texto);

  Future<List<String>> idiomasDeTraducao() => _api.idiomasDeTraducao();

  Future<bool> modeloBaixado(String idioma) => _api.modeloBaixado(idioma);

  Future<void> baixarModelos(
    String origem,
    String destino, {
    required bool permitirDadosMoveis,
  }) => _api.baixarModelos(origem, destino, permitirDadosMoveis);

  Future<String> traduzir(String texto, String origem, String destino) =>
      _api.traduzir(texto, origem, destino);

  /// Fase 5: os modelos que estão no aparelho.
  Future<List<String>> modelosBaixados() => _api.modelosBaixados();

  /// Fase 5: baixa o modelo de 1 idioma.
  Future<void> baixarModelo(
    String idioma, {
    required bool permitirDadosMoveis,
  }) => _api.baixarModelo(idioma, permitirDadosMoveis);

  /// Fase 5: apaga o modelo de 1 idioma.
  Future<void> apagarModelo(String idioma) => _api.apagarModelo(idioma);
}
