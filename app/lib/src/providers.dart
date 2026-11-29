import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

import 'ambiente.dart';
import 'infra/controle_da_camera_nativo.dart';
import 'infra/fonte_de_frames_nativa.dart';
import 'infra/fonte_permissao_camera_nativa.dart';

/// Ambiente do build (flavor). Nos testes, troque com `overrideWithValue`.
final ambienteProvider = Provider<Ambiente>((ref) => Ambiente.atual);

/// Fonte da permissão de câmera. Nos testes, use a `FontePermissaoCameraFake`.
final fontePermissaoCameraProvider = Provider<FontePermissaoCamera>(
  (ref) => FontePermissaoCameraNativa(),
);

/// Estado atual da permissão de câmera.
final permissaoCameraProvider = FutureProvider<PermissaoCamera>(
  (ref) => ref.watch(fontePermissaoCameraProvider).status(),
);

/// Fonte dos frames do OCR. Nos testes, use a `FonteDeFramesDeTextoFake`.
final fonteDeFramesProvider = Provider<FonteDeFramesDeTexto>(
  (ref) => FonteDeFramesNativa(),
);

/// Último frame analisado. O `StreamProvider` guarda só o valor mais recente:
/// a tela desenha sempre o frame atual e descarta os antigos.
final frameDeTextoProvider = StreamProvider<FrameDeTexto>(
  (ref) => ref.watch(fonteDeFramesProvider).frames,
);

/// Comandos para a câmera nativa (lente e modo do preview). Nos testes, use o
/// `ControleDaCameraFake`.
final controleDaCameraProvider = Provider<ControleDaCamera>(
  (ref) => ControleDaCameraNativo(),
);
