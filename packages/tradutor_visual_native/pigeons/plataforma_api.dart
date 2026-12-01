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

/// O modelo do OCR (Fase 4). Cada valor é um reconhecedor do ML Kit.
enum EscritaMsg { latina, chinesa, japonesa, coreana }

/// O transporte da rede ativa (Fase 5). O Dart decide se pode baixar.
enum TipoDeRedeMsg { wifi, dadosMoveis, outra, nenhuma }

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
    required this.escrita,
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

  /// O modelo que leu este frame. Durante uma sondagem, ele é diferente da
  /// escrita da tela.
  EscritaMsg escrita;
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

  /// Escolhe o modelo do OCR para os próximos frames (Fase 4). O Kotlin cria
  /// o reconhecedor na primeira vez e guarda para as próximas.
  void usarEscrita(EscritaMsg escrita);

  /// O transporte da rede ativa agora (Fase 5), pelo `ConnectivityManager`.
  TipoDeRedeMsg redeAtual();

  /// Os bytes livres na partição dos dados do app (Fase 5), pelo `StatFs`.
  int espacoLivreEmBytes();

  /// Copia a imagem que o `PreviewView` mostra agora, em JPEG, para o modo
  /// "congelar". É nulo quando o preview ainda não tem imagem.
  @async
  Uint8List? capturarPreview();
}

/// Um idioma provável de um texto, como o Language ID do ML Kit devolve.
class IdiomaIdentificadoMsg {
  IdiomaIdentificadoMsg({required this.codigo, required this.confianca});

  /// Código BCP-47 (por exemplo, `en`, `ja-Latn`) ou `und`.
  String codigo;

  /// De 0 a 1.
  double confianca;
}

/// Language ID e tradução do ML Kit, no aparelho. Fase 3.
///
/// Os métodos são assíncronos: o ML Kit devolve uma `Task`, e o Pigeon
/// responde ao Dart no listener dela.
@HostApi()
abstract class TraducaoHostApi {
  /// Todos os idiomas prováveis do [texto], com a confiança, sem filtro. O
  /// Dart aplica o limite de confiança.
  @async
  List<IdiomaIdentificadoMsg> identificarIdiomas(String texto);

  /// Códigos BCP-47 que o ML Kit Translation aceita.
  List<String> idiomasDeTraducao();

  /// `true` se o modelo de tradução do [idioma] está no aparelho.
  @async
  bool modeloBaixado(String idioma);

  /// Baixa os modelos do par, se faltarem. Sem [permitirDadosMoveis], o
  /// download só acontece em Wi-Fi.
  @async
  void baixarModelos(String origem, String destino, bool permitirDadosMoveis);

  /// Fase 5: os códigos dos modelos de tradução que estão no aparelho.
  @async
  List<String> modelosBaixados();

  /// Fase 5: baixa o modelo de 1 idioma.
  @async
  void baixarModelo(String idioma, bool permitirDadosMoveis);

  /// Fase 5: apaga o modelo de 1 idioma. O Kotlin fecha antes os tradutores
  /// abertos que usam o idioma.
  @async
  void apagarModelo(String idioma);

  /// Traduz o [texto]. Falha se um dos modelos do par não está no aparelho.
  @async
  String traduzir(String texto, String origem, String destino);
}

/// Resultado do OCR de cada frame analisado, do Kotlin para o Dart.
@EventChannelApi()
abstract class PlataformaEventApi {
  FrameDeTextoMsg frames();
}
