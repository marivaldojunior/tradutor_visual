import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

import '../../providers.dart';
import '../modelos/modelos_page.dart';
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
          Text('App 2 · Fase 5', style: tema.textTheme.titleMedium),
          const SizedBox(height: 8),
          const Text(
            'Tradução ao vivo: o app identifica o idioma de cada bloco e '
            'desenha a tradução no lugar do texto original. Ele lê o alfabeto '
            'latino, o chinês, o japonês e o coreano, e escolhe o modelo do '
            'OCR sozinho. Use o modo "congelar" para ler com calma. Os '
            'modelos de tradução (cerca de 30 MB por idioma) são baixados '
            'quando você pedir.',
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
            icon: const Icon(Icons.translate),
            label: const Text('Abrir o tradutor ao vivo'),
          ),
          const SizedBox(height: 8),
          // A tela de modelos abre sem a câmera: ela só lê o ML Kit, a rede
          // e o espaço.
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ModelosPage()),
            ),
            icon: const Icon(Icons.download_for_offline_outlined),
            label: const Text('Modelos de tradução'),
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
