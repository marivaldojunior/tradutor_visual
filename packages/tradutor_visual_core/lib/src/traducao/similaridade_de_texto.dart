import 'dart:math' as math;

import 'cache_de_traducoes.dart';

/// Só os primeiros caracteres entram na conta. A distância de edição custa
/// O(n × m), e 2 blocos de 1.000 caracteres custariam 1 milhão de passos por
/// par, em cada frame. 120 caracteres bastam para saber se é o mesmo bloco.
const _maximoDeCaracteres = 120;

/// Semelhança entre 2 textos do OCR, de 0 (nada em comum) a 1 (iguais).
///
/// É `1 − distância de edição / tamanho do maior texto`, depois de
/// normalizar os espaços e passar para minúsculas. O OCR erra letras soltas
/// entre frames ("Café" e "Cafe", "5,00" e "5.00"). A distância de edição
/// conta cada letra trocada como um passo, então esses casos ficam perto
/// de 1.
double similaridadeDeTexto(String a, String b) {
  final x = _preparar(a);
  final y = _preparar(b);
  if (x == y) return 1;
  final maior = math.max(x.length, y.length);
  if (maior == 0) return 1;
  return 1 - _distancia(x, y) / maior;
}

String _preparar(String texto) {
  final t = normalizarTexto(texto).toLowerCase();
  return t.length > _maximoDeCaracteres
      ? t.substring(0, _maximoDeCaracteres)
      : t;
}

/// Distância de Levenshtein com 2 linhas da tabela, e não a tabela inteira.
int _distancia(String a, String b) {
  var anterior = List<int>.generate(b.length + 1, (j) => j);
  var atual = List<int>.filled(b.length + 1, 0);
  for (var i = 1; i <= a.length; i++) {
    atual[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final troca = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      atual[j] = math.min(
        math.min(atual[j - 1] + 1, anterior[j] + 1),
        anterior[j - 1] + troca,
      );
    }
    final t = anterior;
    anterior = atual;
    atual = t;
  }
  return anterior[b.length];
}
