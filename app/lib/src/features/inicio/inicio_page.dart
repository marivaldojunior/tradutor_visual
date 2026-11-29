import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

import '../../providers.dart';
import '../ocr/ocr_ao_vivo_page.dart';

/// Tela inicial: pede a permissão de câmera e abre o OCR ao vivo.
class InicioPage extends ConsumerWidget {
  const InicioPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final permissao = ref.watch(permissaoCameraProvider);

    return Scaffold(
      appBar: AppBar(title: Text(ref.watch(ambienteProvider).nomeDoApp)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('App 2 · Fase 2', style: tema.textTheme.titleMedium),
          const SizedBox(height: 8),
          const Text(
            'OCR ao vivo com as coordenadas certas em retrato, paisagem e na '
            'câmera frontal. No flavor dev, o modo de depuração desenha a '
            'grade e os cantos da imagem analisada.',
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Permissão de câmera'),
              subtitle: Text(switch (permissao) {
                AsyncData(:final value) => _descricao(value),
                AsyncError() => 'Erro ao consultar a permissão',
                _ => 'Consultando…',
              }),
              trailing: permissao.value == PermissaoCamera.negada
                  ? FilledButton(
                      onPressed: () async {
                        await ref
                            .read(fontePermissaoCameraProvider)
                            .solicitar();
                        ref.invalidate(permissaoCameraProvider);
                      },
                      child: const Text('Permitir'),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            // A câmera só abre com a permissão concedida: sem permissão, o
            // CameraX falha ao vincular e o preview fica preto.
            onPressed: permissao.value == PermissaoCamera.concedida
                ? () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const OcrAoVivoPage(),
                    ),
                  )
                : null,
            icon: const Icon(Icons.document_scanner_outlined),
            label: const Text('Abrir OCR ao vivo'),
          ),
        ],
      ),
    );
  }

  static String _descricao(PermissaoCamera permissao) => switch (permissao) {
    PermissaoCamera.concedida => 'Concedida',
    PermissaoCamera.negada => 'Negada',
    PermissaoCamera.negadaPermanentemente =>
      'Bloqueada: libere nas configurações do Android',
  };
}
