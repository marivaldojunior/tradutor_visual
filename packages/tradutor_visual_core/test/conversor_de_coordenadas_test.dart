import 'package:test/test.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

void main() {
  group('ConversorDeCoordenadas (FILL_CENTER)', () {
    test('mesma proporção: só escala, sem deslocamento', () {
      const conversor = ConversorDeCoordenadas(
        larguraImagem: 480,
        alturaImagem: 640,
        larguraTela: 960,
        alturaTela: 1280,
      );

      expect(conversor.escala, 2);
      expect(
        conversor.paraTela(const Retangulo(10, 20, 30, 40)),
        const Retangulo(20, 40, 60, 80),
      );
    });

    test('tela mais alta: a imagem cobre a altura e corta os lados', () {
      const conversor = ConversorDeCoordenadas(
        larguraImagem: 480,
        alturaImagem: 640,
        larguraTela: 400,
        alturaTela: 900,
      );

      expect(conversor.escala, closeTo(1.40625, 1e-9));
      expect(conversor.deslocamentoX, closeTo(-137.5, 1e-9));
      expect(conversor.deslocamentoY, 0);
      // O centro da imagem cai no centro da tela.
      final centro = conversor.paraTela(const Retangulo(240, 320, 0, 0));
      expect(centro.esquerda, closeTo(200, 1e-9));
      expect(centro.topo, closeTo(450, 1e-9));
    });

    test('espelhar inverte o eixo X (câmera frontal)', () {
      const conversor = ConversorDeCoordenadas(
        larguraImagem: 100,
        alturaImagem: 100,
        larguraTela: 100,
        alturaTela: 100,
        espelhar: true,
      );

      expect(
        conversor.paraTela(const Retangulo(0, 0, 20, 10)),
        const Retangulo(80, 0, 20, 10),
      );
    });
  });

  test('a fonte fake descarta frames durante a pausa', () async {
    final fonte = FonteDeFramesDeTextoFake();
    final recebidos = <FrameDeTexto>[];
    final assinatura = fonte.frames.listen(recebidos.add);
    const frame = FrameDeTexto(larguraImagem: 1, alturaImagem: 1, blocos: []);

    await fonte.pausar();
    fonte.emitir(frame);
    await fonte.retomar();
    fonte.emitir(frame);
    await Future<void>.delayed(Duration.zero);

    expect(recebidos, hasLength(1));
    await assinatura.cancel();
    await fonte.fechar();
  });
}
