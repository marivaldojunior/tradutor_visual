import 'package:flutter_test/flutter_test.dart';
import 'package:tradutor_visual_app/src/infra/servico_de_traducao_nativo.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';
import 'package:tradutor_visual_native/tradutor_visual_native.dart';

void main() {
  test('converte os candidatos do Pigeon sem filtrar nada', () {
    final idiomas = ServicoDeTraducaoNativo.converter([
      IdiomaIdentificadoMsg(codigo: 'en', confianca: 0.7),
      IdiomaIdentificadoMsg(codigo: 'ja-Latn', confianca: 0.02),
      IdiomaIdentificadoMsg(codigo: 'und', confianca: 0.01),
    ]);

    // O adaptador não aplica o limite de confiança: isso é do _core.
    expect(idiomas, const [
      IdiomaIdentificado('en', 0.7),
      IdiomaIdentificado('ja-Latn', 0.02),
      IdiomaIdentificado(codigoIndefinido, 0.01),
    ]);
  });
}
