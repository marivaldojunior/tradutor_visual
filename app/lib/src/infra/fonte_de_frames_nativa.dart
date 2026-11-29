import 'package:tradutor_visual_core/tradutor_visual_core.dart';
import 'package:tradutor_visual_native/tradutor_visual_native.dart';

/// Adaptador entre o plugin e a interface do `_core`: converte os tipos do
/// Pigeon (`...Msg`) nos tipos do domínio.
///
/// Aqui só os tipos mudam: o tamanho continua bruto e a rotação continua a
/// do frame. Toda a conta fica no `ConversorDeCoordenadas`.
final class FonteDeFramesNativa implements FonteDeFramesDeTexto {
  FonteDeFramesNativa({PlataformaNativa? plataforma})
    : _plataforma = plataforma ?? PlataformaNativa();

  final PlataformaNativa _plataforma;

  @override
  Stream<FrameDeTexto> get frames => _plataforma.frames.map(converter);

  /// Público para os testes do adaptador.
  static FrameDeTexto converter(FrameDeTextoMsg msg) => FrameDeTexto(
    larguraBruta: msg.larguraBruta.toDouble(),
    alturaBruta: msg.alturaBruta.toDouble(),
    rotacao: RotacaoDaImagem.deGraus(msg.rotacaoGraus),
    lente: msg.lenteFrontal ? LenteDaCamera.frontal : LenteDaCamera.traseira,
    larguraPreview: msg.larguraPreview?.toDouble(),
    alturaPreview: msg.alturaPreview?.toDouble(),
    blocos: [
      for (final bloco in msg.blocos)
        BlocoDeTexto(
          texto: bloco.texto,
          retangulo: Retangulo(
            bloco.retangulo.esquerda,
            bloco.retangulo.topo,
            bloco.retangulo.direita - bloco.retangulo.esquerda,
            bloco.retangulo.base - bloco.retangulo.topo,
          ),
        ),
    ],
  );

  @override
  Future<void> pausar() => _plataforma.pausarAnalise();

  @override
  Future<void> retomar() => _plataforma.retomarAnalise();
}
