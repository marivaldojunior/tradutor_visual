/// Cache em memória com limite de itens. Quando enche, sai o item usado há
/// mais tempo (LRU, *least recently used*).
///
/// Por que LRU: numa cena da câmera, os mesmos textos voltam a cada frame.
/// Os textos de uma cena antiga (outra página do cardápio) não voltam, e o
/// LRU descarta esses primeiro.
///
/// A ordem fica no mapa: ler um item tira e põe de novo no fim.
/// O primeiro item é sempre o usado há mais tempo. As 2 operações são O(1).
final class CacheLru<K, V> {
  CacheLru({required this.limite})
    : assert(limite > 0, 'o limite precisa ser maior que 0');

  final int limite;
  // O mapa literal do Dart já é um LinkedHashMap (guarda a ordem).
  final _itens = <K, V>{};

  int get length => _itens.length;

  /// O valor de [chave], ou nulo. Marca o item como usado agora.
  V? buscar(K chave) {
    final valor = _itens.remove(chave);
    if (valor == null) return null;
    _itens[chave] = valor;
    return valor;
  }

  /// Guarda o valor e tira o item mais antigo se passar do [limite].
  void guardar(K chave, V valor) {
    _itens
      ..remove(chave)
      ..[chave] = valor;
    if (_itens.length > limite) _itens.remove(_itens.keys.first);
  }

  bool contem(K chave) => _itens.containsKey(chave);

  void limpar() => _itens.clear();
}
