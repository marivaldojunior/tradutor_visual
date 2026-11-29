// Contrato da ponte Flutter <-> Kotlin. O Pigeon lê este arquivo e gera o
// código Dart e Kotlin. Para gerar de novo, rode na raiz do monorepo:
//   dart run melos run pigeon
import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/plataforma_api.g.dart',
    dartPackageName: 'tradutor_visual_native',
    kotlinOut:
        'android/src/main/kotlin/com/tradutorvisual/tradutor_visual_native/PlataformaApi.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'com.tradutorvisual.tradutor_visual_native',
    ),
  ),
)
/// Estado da permissão de câmera.
enum StatusPermissaoMsg { concedida, negada, negadaPermanentemente }

/// Retângulo em pixels da imagem analisada, já na orientação "em pé"
/// (o ML Kit devolve as caixas depois de aplicar a rotação do frame).
class RetanguloMsg {
  RetanguloMsg({
    required this.esquerda,
    required this.topo,
    required this.direita,
    required this.base,
  });

  double esquerda;
  double topo;
  double direita;
  double base;
}

class BlocoDeTextoMsg {
  BlocoDeTextoMsg({required this.texto, required this.retangulo});

  String texto;
  RetanguloMsg retangulo;
}

/// Resultado do OCR de um frame. A largura e a altura são da imagem "em pé",
/// para o Dart converter as caixas para a tela.
class FrameDeTextoMsg {
  FrameDeTextoMsg({
    required this.larguraImagem,
    required this.alturaImagem,
    required this.blocos,
    required this.timestampMs,
  });

  int larguraImagem;
  int alturaImagem;
  List<BlocoDeTextoMsg> blocos;
  int timestampMs;
}

/// Métodos que o Dart chama no Kotlin. Cada fase adiciona métodos aqui.
@HostApi()
abstract class PlataformaHostApi {
  StatusPermissaoMsg statusPermissaoCamera();

  @async
  StatusPermissaoMsg solicitarPermissaoCamera();

  /// Para de analisar os frames. O preview continua.
  void pausarAnalise();

  void retomarAnalise();
}

/// Resultado do OCR de cada frame analisado, do Kotlin para o Dart.
@EventChannelApi()
abstract class PlataformaEventApi {
  FrameDeTextoMsg frames();
}
