import 'package:flutter_test/flutter_test.dart';
import 'package:tradutor_visual_app/src/infra/fonte_de_frames_nativa.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';
import 'package:tradutor_visual_native/tradutor_visual_native.dart';

void main() {
  FrameDeTextoMsg msg({
    int rotacao = 90,
    bool frontal = false,
    int? larguraPreview,
    EscritaMsg escrita = EscritaMsg.latina,
  }) => FrameDeTextoMsg(
    larguraBruta: 1280,
    alturaBruta: 960,
    rotacaoGraus: rotacao,
    lenteFrontal: frontal,
    larguraPreview: larguraPreview,
    alturaPreview: larguraPreview == null ? null : 1080,
    blocos: [
      BlocoDeTextoMsg(
        texto: 'MENU',
        retangulo: RetanguloMsg(esquerda: 10, topo: 20, direita: 110, base: 50),
      ),
    ],
    timestampMs: 0,
    escrita: escrita,
  );

  test('mantém o tamanho bruto e converte a rotação e a lente', () {
    final frame = FonteDeFramesNativa.converter(
      msg(rotacao: 270, frontal: true, larguraPreview: 1440),
    );

    expect(frame.larguraBruta, 1280);
    expect(frame.alturaBruta, 960);
    expect(frame.rotacao, RotacaoDaImagem.graus270);
    expect(frame.lente, LenteDaCamera.frontal);
    expect(frame.larguraPreview, 1440);
    expect(frame.alturaPreview, 1080);
  });

  test('a caixa do Pigeon (lados) vira posição e tamanho', () {
    final frame = FonteDeFramesNativa.converter(msg());

    expect(frame.blocos.single.retangulo, const Retangulo(10, 20, 100, 30));
    expect(frame.lente, LenteDaCamera.traseira);
    expect(frame.larguraPreview, isNull);
  });

  test('uma rotação inválida é um erro da ponte', () {
    expect(
      () => FonteDeFramesNativa.converter(msg(rotacao: 45)),
      throwsArgumentError,
    );
  });

  test('converte a escrita do modelo que leu o frame (Fase 4)', () {
    for (final (msgEscrita, escrita) in [
      (EscritaMsg.latina, Escrita.latina),
      (EscritaMsg.chinesa, Escrita.chinesa),
      (EscritaMsg.japonesa, Escrita.japonesa),
      (EscritaMsg.coreana, Escrita.coreana),
    ]) {
      expect(
        FonteDeFramesNativa.converter(msg(escrita: msgEscrita)).escrita,
        escrita,
      );
    }
  });
}
