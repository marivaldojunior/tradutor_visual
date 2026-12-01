import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

import '../traducao/idioma_de_destino.dart';
import 'modelos_notifier.dart';

/// Baixar e apagar os modelos de tradução (Fase 5).
class ModelosPage extends ConsumerWidget {
  const ModelosPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(modelosProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Modelos de tradução'),
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.read(modelosProvider.notifier).recarregar(),
          ),
        ],
      ),
      body: switch (estado) {
        AsyncData(:final value) => _Conteudo(value),
        AsyncError(:final error) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Não foi possível ler os modelos: $error'),
          ),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _Conteudo extends ConsumerWidget {
  const _Conteudo(this.estado);

  final EstadoDosModelos estado;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(modelosProvider.notifier);
    final destino = ref.watch(idiomaDeDestinoProvider);
    final tema = Theme.of(context);
    return ListView(
      children: [
        Card(
          margin: const EdgeInsets.all(16),
          child: Column(
            children: [
              ListTile(
                leading: Icon(_iconeDaRede(estado.aparelho.rede)),
                title: Text('Rede: ${_nomeDaRede(estado.aparelho.rede)}'),
                subtitle: Text(
                  'Espaço livre: '
                  '${formatarBytes(estado.aparelho.espacoLivreBytes)}',
                ),
              ),
              SwitchListTile(
                title: const Text('Permitir dados móveis'),
                subtitle: const Text(
                  'Cada modelo tem cerca de 30 MB. Sem esta opção, o app só '
                  'baixa no Wi-Fi.',
                ),
                value: estado.permitirDadosMoveis,
                onChanged: notifier.permitirDadosMoveis,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            'Os modelos ficam no aparelho, e a tradução funciona sem '
            'internet depois do download.',
            style: tema.textTheme.bodySmall,
          ),
        ),
        for (final modelo in estado.modelos)
          _ItemDoModelo(
            modelo: modelo,
            destino: modelo.codigo == destino,
            emAndamento: estado.emAndamento.contains(modelo.codigo),
          ),
      ],
    );
  }

  static IconData _iconeDaRede(TipoDeRede rede) => switch (rede) {
    TipoDeRede.wifi => Icons.wifi,
    TipoDeRede.dadosMoveis => Icons.signal_cellular_alt,
    TipoDeRede.outra => Icons.lan_outlined,
    TipoDeRede.nenhuma => Icons.signal_wifi_off,
  };

  static String _nomeDaRede(TipoDeRede rede) => switch (rede) {
    TipoDeRede.wifi => 'Wi-Fi',
    TipoDeRede.dadosMoveis => 'dados móveis',
    TipoDeRede.outra => 'outra conexão',
    TipoDeRede.nenhuma => 'sem conexão',
  };
}

class _ItemDoModelo extends ConsumerWidget {
  const _ItemDoModelo({
    required this.modelo,
    required this.destino,
    required this.emAndamento,
  });

  final ModeloDeIdioma modelo;
  final bool destino;
  final bool emAndamento;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final codigo = modelo.codigo;
    final embutido = codigo == RegraDeModelos.idiomaEmbutido;
    final nome = nomeDoIdioma(codigo);
    final situacao = emAndamento
        ? 'Em andamento…'
        : embutido
        ? 'Vem com o app'
        : modelo.baixado
        ? 'No aparelho'
        : 'Não baixado';
    return ListTile(
      leading: Icon(
        modelo.baixado ? Icons.download_done : Icons.cloud_outlined,
      ),
      title: Text(destino ? '$nome (destino)' : nome),
      subtitle: Text(situacao),
      trailing: switch ((emAndamento, modelo.baixado, embutido)) {
        (true, _, _) => const SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        (false, _, true) => null,
        (false, true, false) => IconButton(
          tooltip: 'Apagar $nome',
          icon: const Icon(Icons.delete_outline),
          onPressed: () => _apagar(context, ref),
        ),
        (false, false, _) => IconButton(
          tooltip: 'Baixar $nome',
          icon: const Icon(Icons.download),
          onPressed: () => _baixar(context, ref),
        ),
      },
    );
  }

  Future<void> _baixar(BuildContext context, WidgetRef ref) async {
    final mensageiro = ScaffoldMessenger.of(context);
    void avisar(String texto) =>
        mensageiro.showSnackBar(SnackBar(content: Text(texto)));
    try {
      final decisao = await ref
          .read(modelosProvider.notifier)
          .baixar(modelo.codigo);
      switch (decisao) {
        case PodeBaixar():
          break;
        case PrecisaDeWifi():
          avisar('Conecte-se a um Wi-Fi ou permita os dados móveis.');
        case SemRede():
          avisar('Sem conexão. Conecte-se para baixar o modelo.');
        case SemEspaco(:final necessarioBytes, :final livreBytes):
          avisar(
            'Espaço insuficiente: o download precisa de '
            '${formatarBytes(necessarioBytes)} livres, e o aparelho tem '
            '${formatarBytes(livreBytes)}.',
          );
      }
    } on Object catch (erro) {
      avisar('O download falhou: $erro');
    }
  }

  Future<void> _apagar(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(modelosProvider.notifier);
    final decisao = notifier.avaliarApagar(modelo.codigo);
    final nome = nomeDoIdioma(modelo.codigo);
    final aviso = switch (decisao) {
      NaoPodeApagar(:final motivo) => motivo,
      ApagarComAviso(:final aviso) => aviso,
      PodeApagar() => null,
    };
    if (decisao is NaoPodeApagar) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(aviso!)));
      return;
    }
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: Text('Apagar o modelo de $nome?'),
        content: Text(
          [
            'O espaço volta para o aparelho. Para traduzir de novo, o app '
                'precisa baixar o modelo outra vez.',
            ?aviso,
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(contexto).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(contexto).pop(true),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );
    if (confirmou != true) return;
    await notifier.apagar(modelo.codigo);
  }
}
