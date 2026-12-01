import 'package:test/test.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';

void main() {
  const mb = 1024 * 1024;
  const regra = RegraDeModelos();

  EstadoDoAparelho aparelho(TipoDeRede rede, {int livreMb = 4000}) =>
      EstadoDoAparelho(rede: rede, espacoLivreBytes: livreMb * mb);

  group('podeBaixar', () {
    test('no Wi-Fi, com espaço, pode baixar', () {
      expect(
        regra.podeBaixar(aparelho(TipoDeRede.wifi), permitirDadosMoveis: false),
        isA<PodeBaixar>(),
      );
    });

    test('nos dados móveis, só com a permissão do usuário', () {
      expect(
        regra.podeBaixar(
          aparelho(TipoDeRede.dadosMoveis),
          permitirDadosMoveis: false,
        ),
        isA<PrecisaDeWifi>(),
      );
      expect(
        regra.podeBaixar(
          aparelho(TipoDeRede.dadosMoveis),
          permitirDadosMoveis: true,
        ),
        isA<PodeBaixar>(),
      );
    });

    test('sem rede, não baixa', () {
      expect(
        regra.podeBaixar(
          aparelho(TipoDeRede.nenhuma),
          permitirDadosMoveis: true,
        ),
        isA<SemRede>(),
      );
    });

    test('o espaço precisa cobrir o modelo e a reserva', () {
      // 30 MB do modelo + 200 MB de reserva = 230 MB.
      final pouco = regra.podeBaixar(
        aparelho(TipoDeRede.wifi, livreMb: 229),
        permitirDadosMoveis: false,
      );
      expect(pouco, isA<SemEspaco>());
      expect((pouco as SemEspaco).necessarioBytes, 230 * mb);
      expect(
        regra.podeBaixar(
          aparelho(TipoDeRede.wifi, livreMb: 230),
          permitirDadosMoveis: false,
        ),
        isA<PodeBaixar>(),
      );
    });
  });

  group('podeApagar', () {
    test('o inglês não pode ser apagado', () {
      expect(
        regra.podeApagar('en', idiomaDeDestino: 'pt'),
        isA<NaoPodeApagar>(),
      );
    });

    test('o idioma de destino pede confirmação com aviso', () {
      expect(
        regra.podeApagar('pt', idiomaDeDestino: 'pt'),
        isA<ApagarComAviso>(),
      );
      expect(regra.podeApagar('fr', idiomaDeDestino: 'pt'), isA<PodeApagar>());
    });
  });

  test(
    'a lista mostra os baixados primeiro e inclui os de fora da vitrine',
    () {
      final lista = listarModelos(
        vitrine: ['pt', 'en', 'es', 'ja'],
        baixados: {'en', 'ja', 'ru'},
      );
      expect(lista.map((m) => (m.codigo, m.baixado)), [
        ('en', true),
        ('ja', true),
        ('ru', true),
        ('pt', false),
        ('es', false),
      ]);
    },
  );

  test('formatarBytes usa MB e GB com vírgula', () {
    expect(formatarBytes(230 * mb), '230 MB');
    expect(formatarBytes(1536 * mb), '1,5 GB');
  });

  test('o serviço fake baixa e apaga 1 modelo', () async {
    final servico = ServicoDeTraducaoFake(baixados: {'en'});
    await servico.baixarModelo('fr', permitirDadosMoveis: false);
    expect(await servico.modelosBaixados(), {'en', 'fr'});
    await servico.apagarModelo('fr');
    expect(await servico.modelosBaixados(), {'en'});
    expect(servico.apagados, ['fr']);
  });
}
