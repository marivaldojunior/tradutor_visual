import 'package:test/test.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

void main() {
  test('escalar multiplica posição e tamanho pelos fatores', () {
    const original = Retangulo(10, 20, 100, 50);

    expect(original.escalar(2, 0.5), const Retangulo(20, 10, 200, 25));
  });

  test('direita e base somam posição e tamanho', () {
    const r = Retangulo(10, 20, 100, 50);

    expect(r.direita, 110);
    expect(r.base, 70);
  });
}
