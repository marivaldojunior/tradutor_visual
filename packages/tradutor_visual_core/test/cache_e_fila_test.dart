import 'dart:async';

import 'package:test/test.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

void main() {
  group('CacheLru', () {
    test('ao passar do limite, sai o item usado há mais tempo', () {
      final cache = CacheLru<String, int>(limite: 2)
        ..guardar('a', 1)
        ..guardar('b', 2)
        ..guardar('c', 3);

      expect(cache.contem('a'), isFalse);
      expect(cache.buscar('b'), 2);
      expect(cache.buscar('c'), 3);
      expect(cache.length, 2);
    });

    test('ler um item marca o item como usado agora', () {
      final cache = CacheLru<String, int>(limite: 2)
        ..guardar('a', 1)
        ..guardar('b', 2);

      cache
        ..buscar('a')
        ..guardar('c', 3);

      expect(cache.contem('a'), isTrue);
      expect(cache.contem('b'), isFalse);
    });

    test('guardar a mesma chave troca o valor sem crescer', () {
      final cache = CacheLru<String, int>(limite: 2)
        ..guardar('a', 1)
        ..guardar('a', 9);

      expect(cache.length, 1);
      expect(cache.buscar('a'), 9);
    });
  });

  group('CacheDeTraducoes', () {
    test('normaliza as quebras de linha e os espaços da chave', () {
      final cache = CacheDeTraducoes()
        ..guardar(
          'Café com\nleite ',
          'Coffee with milk',
          origem: 'pt',
          destino: 'en',
        );

      expect(
        cache.buscar('Café  com leite', origem: 'pt', destino: 'en'),
        'Coffee with milk',
      );
    });

    test('a origem e o destino fazem parte da chave', () {
      final cache = CacheDeTraducoes()
        ..guardar('gift', 'presente', origem: 'en', destino: 'pt');

      expect(cache.buscar('gift', origem: 'de', destino: 'pt'), isNull);
      expect(cache.buscar('gift', origem: 'en', destino: 'es'), isNull);
    });

    test('as maiúsculas continuam diferentes', () {
      final cache = CacheDeTraducoes()
        ..guardar('US', 'EUA', origem: 'en', destino: 'pt');

      expect(cache.buscar('us', origem: 'en', destino: 'pt'), isNull);
    });

    test('respeita o limite', () {
      final cache = CacheDeTraducoes(limite: 1)
        ..guardar('a', 'A', origem: 'en', destino: 'pt')
        ..guardar('b', 'B', origem: 'en', destino: 'pt');

      expect(cache.length, 1);
      expect(cache.buscar('a', origem: 'en', destino: 'pt'), isNull);
    });
  });

  test('normalizarTexto junta as linhas e tira as pontas', () {
    expect(normalizarTexto('  Prato\n do\tdia \n'), 'Prato do dia');
  });

  group('FilaDeTarefas', () {
    late List<Completer<void>> abertas;
    late List<int> iniciadas;

    Future<void> Function() tarefa(int chave) => () {
      iniciadas.add(chave);
      final c = Completer<void>();
      abertas.add(c);
      return c.future;
    };

    Future<void> terminarPrimeira() async {
      abertas.removeAt(0).complete();
      await Future<void>.delayed(Duration.zero);
    }

    setUp(() {
      abertas = [];
      iniciadas = [];
    });

    test('roda no máximo 2 tarefas ao mesmo tempo, na ordem', () async {
      final fila = FilaDeTarefas<int>();
      for (var i = 0; i < 4; i++) {
        fila.agendar(i, tarefa(i));
      }

      expect(iniciadas, [0, 1]);
      expect(fila.rodando, 2);
      expect(fila.esperando, 2);

      await terminarPrimeira();
      expect(iniciadas, [0, 1, 2]);
    });

    test('a mesma chave na espera troca a tarefa, sem repetir', () async {
      final fila = FilaDeTarefas<int>(maximoSimultaneo: 1)
        ..agendar(0, tarefa(0))
        ..agendar(1, tarefa(1))
        ..agendar(1, tarefa(10));

      expect(fila.esperando, 1);
      await terminarPrimeira();
      // A tarefa nova da chave 1 roda; a antiga não.
      expect(iniciadas, [0, 10]);
    });

    test('a mesma chave rodando espera a anterior terminar', () async {
      final fila = FilaDeTarefas<int>()
        ..agendar(0, tarefa(0))
        ..agendar(0, tarefa(100));

      expect(iniciadas, [0]);
      expect(fila.rodando, 1);
      expect(fila.esperando, 1);

      await terminarPrimeira();
      expect(iniciadas, [0, 100]);
    });

    test('manterSo descarta da espera os blocos que sumiram', () async {
      final fila = FilaDeTarefas<int>(maximoSimultaneo: 1);
      for (var i = 0; i < 4; i++) {
        fila.agendar(i, tarefa(i));
      }

      fila.manterSo({0, 3});
      expect(fila.esperando, 1);

      await terminarPrimeira();
      expect(iniciadas, [0, 3]);
    });

    test('a vaga volta mesmo quando a tarefa falha', () async {
      final fila = FilaDeTarefas<int>(maximoSimultaneo: 1);
      final erros = <Object>[];
      await runZonedGuarded(() async {
        fila
          ..agendar(0, () async => throw StateError('falhou'))
          ..agendar(1, tarefa(1));
        await Future<void>.delayed(Duration.zero);
      }, (erro, _) => erros.add(erro));

      expect(erros, hasLength(1));
      expect(iniciadas, [1]);
    });
  });
}
