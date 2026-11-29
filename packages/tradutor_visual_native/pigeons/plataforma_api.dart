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

/// `scaleType` do `PreviewView`: `FILL_CENTER` ou `FIT_CENTER`.
enum ModoDeEscalaMsg { preencherCentro, ajustarCentro }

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

/// Resultado do OCR de um frame, com os fatos crus da câmera. O Dart faz
/// toda a conta de coordenadas com estes dados.
class FrameDeTextoMsg {
  FrameDeTextoMsg({
    required this.larguraBruta,
    required this.alturaBruta,
    required this.rotacaoGraus,
    required this.lenteFrontal,
    required this.larguraPreview,
    required this.alturaPreview,
    required this.blocos,
    required this.timestampMs,
  });

  /// Tamanho do buffer como o sensor entrega (`ImageProxy.width/height`),
  /// sem rotação.
  int larguraBruta;
  int alturaBruta;

  /// `ImageInfo.rotationDegrees`: 0, 90, 180 ou 270, no sentido horário.
  int rotacaoGraus;

  /// A lente do vínculo que capturou este frame.
  bool lenteFrontal;

  /// Resolução do stream do Preview, no referencial do sensor. É nula até o
  /// CameraX terminar o vínculo.
  int? larguraPreview;
  int? alturaPreview;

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

  /// Escolhe a lente. Com o preview na tela, o Kotlin abre a câmera de novo.
  void usarLenteFrontal(bool frontal);

  /// Muda o `scaleType` do preview atual e dos próximos.
  void usarModoDeEscala(ModoDeEscalaMsg modo);
}

/// Resultado do OCR de cada frame analisado, do Kotlin para o Dart.
@EventChannelApi()
abstract class PlataformaEventApi {
  FrameDeTextoMsg frames();
}
