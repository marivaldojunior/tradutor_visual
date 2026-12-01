import 'dart:typed_data';

import 'plataforma_api.g.dart' as pigeon;
import 'plataforma_api.g.dart'
    show
        EscritaMsg,
        TipoDeRedeMsg,
        FrameDeTextoMsg,
        ModoDeEscalaMsg,
        PlataformaHostApi,
        StatusPermissaoMsg;

/// Fachada sobre o código gerado pelo Pigeon. O app usa esta classe por meio
/// de adaptadores das interfaces do pacote `_core`.
class PlataformaNativa {
  PlataformaNativa({PlataformaHostApi? api})
    : _api = api ?? PlataformaHostApi();

  final PlataformaHostApi _api;

  /// Um único EventChannel para o app todo, compartilhado entre os ouvintes.
  static final Stream<FrameDeTextoMsg> _frames = pigeon
      .frames()
      .asBroadcastStream();

  /// Resultado do OCR de cada frame. Só recebe dados enquanto o widget
  /// `CameraPreviewNativa` está na tela e a análise não está pausada.
  Stream<FrameDeTextoMsg> get frames => _frames;

  Future<StatusPermissaoMsg> statusPermissaoCamera() =>
      _api.statusPermissaoCamera();

  Future<StatusPermissaoMsg> solicitarPermissaoCamera() =>
      _api.solicitarPermissaoCamera();

  Future<void> pausarAnalise() => _api.pausarAnalise();

  Future<void> retomarAnalise() => _api.retomarAnalise();

  Future<void> usarLenteFrontal(bool frontal) => _api.usarLenteFrontal(frontal);

  Future<void> usarModoDeEscala(ModoDeEscalaMsg modo) =>
      _api.usarModoDeEscala(modo);

  /// Fase 5: o transporte da rede ativa.
  Future<TipoDeRedeMsg> redeAtual() => _api.redeAtual();

  /// Fase 5: os bytes livres na partição dos dados do app.
  Future<int> espacoLivreEmBytes() => _api.espacoLivreEmBytes();

  /// O modelo do OCR para os próximos frames (Fase 4).
  Future<void> usarEscrita(EscritaMsg escrita) => _api.usarEscrita(escrita);

  /// JPEG da imagem que o preview mostra agora, ou nulo sem imagem.
  Future<Uint8List?> capturarPreview() => _api.capturarPreview();
}
