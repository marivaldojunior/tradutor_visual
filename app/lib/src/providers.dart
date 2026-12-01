import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

import 'ambiente.dart';
import 'infra/controle_da_camera_nativo.dart';
import 'infra/fonte_de_frames_nativa.dart';
import 'infra/fonte_permissao_camera_nativa.dart';
import 'infra/informacoes_do_aparelho_nativo.dart';
import 'infra/servico_de_traducao_nativo.dart';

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

/// Comandos para a câmera nativa (lente e modo do preview). Nos testes, use o
/// `ControleDaCameraFake`.
final controleDaCameraProvider = Provider<ControleDaCamera>(
  (ref) => ControleDaCameraNativo(),
);

/// Language ID e tradução do ML Kit. Nos testes, use o
/// `ServicoDeTraducaoFake`.
final servicoDeTraducaoProvider = Provider<ServicoDeTraducao>(
  (ref) => ServicoDeTraducaoNativo(),
);

/// Cache das traduções. Sem `autoDispose`: ele continua quando o usuário sai
/// da tela e volta, e as traduções já feitas não chamam o nativo de novo.
final cacheDeTraducoesProvider = Provider<CacheDeTraducoes>(
  (ref) => CacheDeTraducoes(),
);

/// Fase 5: a rede e o espaço livre do aparelho.
final informacoesDoAparelhoProvider = Provider<InformacoesDoAparelho>(
  (ref) => InformacoesDoAparelhoNativo(),
);
