import 'package:tradutor_visual_core/tradutor_visual_core.dart';
import 'package:tradutor_visual_native/tradutor_visual_native.dart';

/// Adaptador entre o plugin e a interface do `_core`: converte os tipos do
/// Pigeon (`...Msg`) nos tipos do domínio.
final class FonteDeFramesNativa implements FonteDeFramesDeTexto {
  FonteDeFramesNativa({PlataformaNativa? plataforma})
    : _plataforma = plataforma ?? PlataformaNativa();

  final PlataformaNativa _plataforma;

  @override
  Stream<FrameDeTexto> get frames => _plataforma.frames.map(
    (msg) => FrameDeTexto(
      larguraImagem: msg.larguraImagem.toDouble(),
      alturaImagem: msg.alturaImagem.toDouble(),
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
    ),
  );

  @override
  Future<void> pausar() => _plataforma.pausarAnalise();

  @override
  Future<void> retomar() => _plataforma.retomarAnalise();
}
