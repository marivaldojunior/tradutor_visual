import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

import '../../providers.dart';
import '../traducao/idioma_de_destino.dart';

/// O que a tela de modelos mostra.
final class EstadoDosModelos {
  const EstadoDosModelos({
    required this.modelos,
    required this.aparelho,
    this.emAndamento = const {},
    this.permitirDadosMoveis = false,
  });

  final List<ModeloDeIdioma> modelos;
  final EstadoDoAparelho aparelho;

  /// Os idiomas com um download ou uma remoção em andamento.
  final Set<String> emAndamento;

  final bool permitirDadosMoveis;

  EstadoDosModelos copiar({
    List<ModeloDeIdioma>? modelos,
    EstadoDoAparelho? aparelho,
    Set<String>? emAndamento,
    bool? permitirDadosMoveis,
  }) => EstadoDosModelos(
    modelos: modelos ?? this.modelos,
    aparelho: aparelho ?? this.aparelho,
    emAndamento: emAndamento ?? this.emAndamento,
    permitirDadosMoveis: permitirDadosMoveis ?? this.permitirDadosMoveis,
  );
}

/// Liga a tela de modelos ao serviço de tradução e à `RegraDeModelos`.
///
/// `autoDispose`: cada abertura da tela lê de novo os modelos, a rede e o
/// espaço. Um modelo baixado pela tradução ao vivo aparece na próxima vez.
class ModelosNotifier extends AsyncNotifier<EstadoDosModelos> {
  static const regra = RegraDeModelos();

  @override
  Future<EstadoDosModelos> build() async {
    final (modelos, aparelho) = await (_modelos(), _aparelho()).wait;
    return EstadoDosModelos(modelos: modelos, aparelho: aparelho);
  }

  Future<List<ModeloDeIdioma>> _modelos() async => listarModelos(
    vitrine: idiomasDeDestino.keys,
    baixados: await ref.read(servicoDeTraducaoProvider).modelosBaixados(),
  );

  Future<EstadoDoAparelho> _aparelho() =>
      ref.read(informacoesDoAparelhoProvider).estado();

  void permitirDadosMoveis(bool permitir) {
    final atual = state.value;
    if (atual != null) {
      state = AsyncData(atual.copiar(permitirDadosMoveis: permitir));
    }
  }

  /// Baixa o modelo, se a regra deixar, e devolve a decisão para a tela.
  ///
  /// A regra roda com a rede e o espaço **lidos agora**, e não com os da
  /// abertura da tela: a pessoa pode ter saído do Wi-Fi nesse meio-tempo.
  ///
  /// Armadilha do ML Kit: com `requireWifi()` nos dados móveis, a `Task` do
  /// download não falha. Ela fica pendente até aparecer um Wi-Fi, e a tela
  /// mostraria "baixando" para sempre. Por isso, a regra decide antes, e o
  /// app nem chama o ML Kit sem Wi-Fi e sem a permissão dos dados móveis.
  Future<DecisaoDeDownload> baixar(String idioma) async {
    final atual = state.value;
    if (atual == null || atual.emAndamento.contains(idioma)) {
      return const PodeBaixar();
    }
    final aparelho = await _aparelho();
    final decisao = regra.podeBaixar(
      aparelho,
      permitirDadosMoveis: atual.permitirDadosMoveis,
    );
    if (decisao is! PodeBaixar) {
      _atualizar(atual.copiar(aparelho: aparelho));
      return decisao;
    }
    await _emAndamento(idioma, () {
      return ref
          .read(servicoDeTraducaoProvider)
          .baixarModelo(idioma, permitirDadosMoveis: atual.permitirDadosMoveis);
    });
    return decisao;
  }

  DecisaoDeApagar avaliarApagar(String idioma) => regra.podeApagar(
    idioma,
    idiomaDeDestino: ref.read(idiomaDeDestinoProvider),
  );

  Future<void> apagar(String idioma) => _emAndamento(
    idioma,
    () => ref.read(servicoDeTraducaoProvider).apagarModelo(idioma),
  );

  Future<void> recarregar() async {
    final atual = state.value;
    final (modelos, aparelho) = await (_modelos(), _aparelho()).wait;
    final novo = EstadoDosModelos(
      modelos: modelos,
      aparelho: aparelho,
      emAndamento: atual?.emAndamento ?? const {},
      permitirDadosMoveis: atual?.permitirDadosMoveis ?? false,
    );
    _atualizar(novo);
  }

  /// Marca o idioma como "em andamento", roda a [acao] e recarrega a lista
  /// e o espaço livre, com sucesso ou com erro. O erro sobe para a tela.
  Future<void> _emAndamento(String idioma, Future<void> Function() acao) async {
    final atual = state.value;
    if (atual == null) return;
    _atualizar(atual.copiar(emAndamento: {...atual.emAndamento, idioma}));
    try {
      await acao();
    } finally {
      if (ref.mounted) {
        final depois = state.value;
        if (depois != null) {
          _atualizar(
            depois.copiar(emAndamento: {...depois.emAndamento}..remove(idioma)),
          );
        }
        await recarregar();
      }
    }
  }

  void _atualizar(EstadoDosModelos novo) {
    if (ref.mounted) state = AsyncData(novo);
  }
}

final modelosProvider =
    AsyncNotifierProvider.autoDispose<ModelosNotifier, EstadoDosModelos>(
      ModelosNotifier.new,
      // Um erro ao ler os modelos mostra a mensagem e o botão de recarregar.
      retry: (_, _) => null,
    );
