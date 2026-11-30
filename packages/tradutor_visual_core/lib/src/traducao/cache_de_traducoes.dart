import 'cache_lru.dart';

final _espacos = RegExp(r'\s+');

/// Junta as linhas e os espaços repetidos num espaço só e tira as pontas.
///
/// O OCR devolve o mesmo texto com quebras de linha diferentes conforme o
/// ângulo ("Café com\nleite" e "Café\ncom leite"). Normalizado, os 2 viram
/// a mesma chave do cache. O texto normalizado também é o que vai para o
/// tradutor: uma frase quebrada em 2 linhas é traduzida como uma frase.
///
/// As maiúsculas ficam como estão: "US" e "us" têm traduções diferentes, e
/// nomes próprios perdem o sentido em minúsculas.
String normalizarTexto(String texto) => texto.replaceAll(_espacos, ' ').trim();

/// Chave do cache: o par de idiomas e o texto normalizado.
///
/// O idioma de origem faz parte da chave: "gift" em inglês é "presente", e
/// em alemão é "veneno".
typedef ChaveDeTraducao = ({String origem, String destino, String texto});

/// Cache das traduções em memória, com limite (LRU).
///
/// Por que em memória, e não em disco: as traduções de uma cena valem
/// durante o uso da câmera. Um banco (Drift) traria migração e limpeza para
/// pouco ganho. O cache vive num provider sem `autoDispose`, então ele
/// continua quando o usuário sai da tela e volta.
///
/// O limite padrão (500) cobre algumas páginas de cardápio. Cada item tem
/// poucas centenas de bytes, então o cache cheio fica abaixo de 1 MB.
final class CacheDeTraducoes {
  CacheDeTraducoes({int limite = 500})
    : _cache = CacheLru<ChaveDeTraducao, String>(limite: limite);

  final CacheLru<ChaveDeTraducao, String> _cache;

  int get length => _cache.length;

  static ChaveDeTraducao chave(String texto, String origem, String destino) =>
      (origem: origem, destino: destino, texto: normalizarTexto(texto));

  String? buscar(
    String texto, {
    required String origem,
    required String destino,
  }) => _cache.buscar(chave(texto, origem, destino));

  void guardar(
    String texto,
    String traducao, {
    required String origem,
    required String destino,
  }) => _cache.guardar(chave(texto, origem, destino), traducao);

  void limpar() => _cache.limpar();
}
