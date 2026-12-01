/// Plugin Android do App 2: CameraX, OCR, Language ID e tradução do ML Kit,
/// com a ponte gerada pelo Pigeon.
library;

export 'src/camera_preview_nativa.dart';
export 'src/plataforma_api.g.dart'
    show
        BlocoDeTextoMsg,
        EscritaMsg,
        FrameDeTextoMsg,
        IdiomaIdentificadoMsg,
        ModoDeEscalaMsg,
        RetanguloMsg,
        StatusPermissaoMsg,
        TipoDeRedeMsg;
export 'src/plataforma_nativa.dart';
export 'src/traducao_nativa.dart';
