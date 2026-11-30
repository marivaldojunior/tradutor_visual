/// Fila de tarefas assíncronas com um limite de tarefas ao mesmo tempo.
///
/// Cada tarefa tem uma chave (o id do bloco). A fila serve para 3 coisas:
///
/// 1. **Limitar as chamadas ao nativo.** Um cardápio novo traz 30 blocos de
///    uma vez. Sem limite, o Dart mandaria 30 traduções juntas pela ponte.
///    Com o limite, os blocos que somem antes da vez nunca chegam ao nativo.
/// 2. **Guardar só o pedido mais novo de cada chave.** Se a chave já espera,
///    a tarefa nova substitui a antiga, no mesmo lugar da fila. Se a chave
///    roda, a tarefa nova espera a antiga terminar: 2 tarefas da mesma
///    chave nunca rodam juntas.
/// 3. **Descartar o que perdeu o sentido.** [manterSo] tira da espera as
///    chaves dos blocos que sumiram.
///
/// Uma tarefa que já começou não é cancelada: o `Future` do Pigeon não tem
/// cancelamento. Quem chama confere, no fim, se o resultado ainda vale.
///
/// A tarefa trata os próprios erros. A fila só garante que a vaga volta.
final class FilaDeTarefas<K> {
  FilaDeTarefas({this.maximoSimultaneo = 2})
    : assert(maximoSimultaneo > 0, 'o limite precisa ser maior que 0');

  /// 2, e não 1: enquanto uma tradução volta pela ponte, a próxima já roda
  /// no nativo. Mais que 2 ajuda pouco: o ML Kit usa a mesma CPU para todos
  /// os pedidos, e os pedidos a mais só esperam no lado nativo, onde não dá
  /// para descartar.
  final int maximoSimultaneo;

  // O mapa literal do Dart já é um LinkedHashMap (guarda a ordem).
  final _esperando = <K, Future<void> Function()>{};
  final _rodando = <K>{};

  int get esperando => _esperando.length;
  int get rodando => _rodando.length;

  /// `true` se a chave espera ou roda.
  bool contem(K chave) =>
      _esperando.containsKey(chave) || _rodando.contains(chave);

  /// Põe a tarefa na fila, ou troca a tarefa que a chave já tinha na espera.
  void agendar(K chave, Future<void> Function() tarefa) {
    // Num LinkedHashMap, trocar o valor mantém a posição da chave.
    _esperando[chave] = tarefa;
    _iniciarProximas();
  }

  /// Tira da espera as chaves fora de [vivas]. As que rodam continuam.
  void manterSo(Set<K> vivas) =>
      _esperando.removeWhere((chave, _) => !vivas.contains(chave));

  /// Tira todas as tarefas da espera.
  void limpar() => _esperando.clear();

  void _iniciarProximas() {
    while (_rodando.length < maximoSimultaneo) {
      K? proxima;
      for (final chave in _esperando.keys) {
        if (!_rodando.contains(chave)) {
          proxima = chave;
          break;
        }
      }
      if (proxima == null) return;
      final tarefa = _esperando.remove(proxima)!;
      _rodando.add(proxima);
      _rodar(proxima, tarefa);
    }
  }

  Future<void> _rodar(K chave, Future<void> Function() tarefa) async {
    try {
      await tarefa();
    } finally {
      _rodando.remove(chave);
      _iniciarProximas();
    }
  }
}
