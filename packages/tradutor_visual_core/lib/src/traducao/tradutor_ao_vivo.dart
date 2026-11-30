import '../texto/bloco_de_texto.dart';
import '../texto/fonte_de_frames.dart';
import 'cache_de_traducoes.dart';
import 'cache_lru.dart';
import 'decisor_de_idioma.dart';
import 'estabilizador_de_blocos.dart';
import 'fila_de_tarefas.dart';
import 'servico_de_traducao.dart';

/// Em que ponto está a tradução de um bloco.
enum SituacaoDaTraducao {
  /// Ainda não ficou estável. Não vai para o tradutor.
  aguardandoEstabilidade,

  /// Na fila ou no nativo.
  pendente,

  /// A tradução está pronta.
  traduzido,

  /// O texto já está no idioma de destino. Nada a traduzir.
  mesmoIdioma,

  /// O Language ID não decidiu (veja o `DecisorDeIdioma`).
  idiomaIndefinido,

  /// Falta o modelo de um idioma do par. O usuário precisa baixar.
  faltaModelo,

  /// O nativo devolveu um erro.
  falhou,
}

/// Um bloco acompanhado, com a tradução (se já existe).
final class BlocoTraduzido {
  const BlocoTraduzido({
    required this.id,
    required this.bloco,
    required this.estavel,
    required this.situacao,
    this.idiomaDeOrigem,
    this.traducao,
  });

  final int id;

  /// Texto do último frame e caixa suavizada, no referencial em pé.
  final BlocoDeTexto bloco;
  final bool estavel;
  final SituacaoDaTraducao situacao;
  final String? idiomaDeOrigem;

  /// A última tradução pronta. Quando o texto do OCR muda um pouco, a
  /// tradução antiga fica na tela até a nova chegar: assim ela não pisca.
  final String? traducao;
}

/// O que a tela desenha: o último frame, os blocos e o estado dos modelos.
final class QuadroTraduzido {
  const QuadroTraduzido({
    required this.destino,
    this.frame,
    this.blocos = const [],
    this.origensSemModelo = const {},
    this.baixandoModelos = false,
    this.erroDoDownload,
  });

  final String destino;

  /// O último frame recebido. O pintor usa a rotação, a lente e o tamanho
  /// dele na conta das coordenadas.
  final FrameDeTexto? frame;
  final List<BlocoTraduzido> blocos;

  /// Idiomas de origem que precisam de download para traduzir para o
  /// [destino].
  final Set<String> origensSemModelo;
  final bool baixandoModelos;
  final String? erroDoDownload;

  int get traduzidos =>
      blocos.where((b) => b.situacao == SituacaoDaTraducao.traduzido).length;
}

/// Liga o estabilizador, o Language ID, o cache, a fila e o tradutor.
///
/// Fluxo de cada frame ([processar]):
///
/// ```text
///  frame → estabilizador → blocos estáveis com texto novo → fila
///  fila  → idioma (bloco ou frame) → cache? → modelos? → tradutor → cache
/// ```
///
/// Só um texto novo vai para o nativo: o idioma de cada texto e cada
/// tradução ficam em cache. Num cardápio parado, depois do primeiro
/// segundo, nenhum frame chama o nativo.
///
/// O download dos modelos nunca começa sozinho. Cada modelo tem cerca de
/// 30 MB, e o usuário decide quando baixar e se usa os dados móveis
/// ([baixarModelos]).
final class TradutorAoVivo {
  TradutorAoVivo({
    required this._servico,
    required this._cache,
    this._destino = 'pt',
    EstabilizadorDeBlocos? estabilizador,
    this.decisor = const DecisorDeIdioma(),
    FilaDeTarefas<int>? fila,
    this.aoMudar,
  }) : _estabilizador = estabilizador ?? EstabilizadorDeBlocos(),
       _fila = fila ?? FilaDeTarefas<int>();

  final ServicoDeTraducao _servico;
  final CacheDeTraducoes _cache;
  final EstabilizadorDeBlocos _estabilizador;
  final FilaDeTarefas<int> _fila;
  final DecisorDeIdioma decisor;

  /// Chamado a cada mudança: frame novo, tradução pronta, download.
  final void Function(QuadroTraduzido quadro)? aoMudar;

  /// Candidatos do Language ID por texto normalizado. O mesmo texto não
  /// passa duas vezes pelo nativo.
  final _idiomas = CacheLru<String, List<IdiomaIdentificado>>(limite: 200);

  /// Resposta do `modeloBaixado` por idioma. Limpo depois de um download.
  final _modelos = <String, bool>{};
  final _estados = <int, _EstadoDoBloco>{};
  final _origensSemModelo = <String>{};

  String _destino;
  FrameDeTexto? _frame;
  String _textoDoFrame = '';
  Future<Set<String>>? _suportados;
  bool _baixando = false;
  String? _erroDoDownload;
  bool _descartado = false;

  String get destino => _destino;

  QuadroTraduzido get quadro => QuadroTraduzido(
    destino: _destino,
    frame: _frame,
    blocos: [
      for (final b in _estabilizador.blocos)
        BlocoTraduzido(
          id: b.id,
          bloco: b.bloco,
          estavel: b.estavel,
          situacao:
              _estados[b.id]?.situacao ??
              SituacaoDaTraducao.aguardandoEstabilidade,
          idiomaDeOrigem: _estados[b.id]?.idioma,
          traducao: _estados[b.id]?.traducao,
        ),
    ],
    origensSemModelo: Set.unmodifiable(_origensSemModelo),
    baixandoModelos: _baixando,
    erroDoDownload: _erroDoDownload,
  );

  /// Recebe um frame do OCR. Agenda a tradução dos blocos estáveis com
  /// texto novo e descarta os pedidos dos blocos que sumiram.
  void processar(FrameDeTexto frame) {
    if (_descartado) return;
    _frame = frame;
    _textoDoFrame = normalizarTexto(frame.blocos.map((b) => b.texto).join(' '));
    _estabilizador.atualizar(frame);
    _agendarEstaveis();
    _avisar();
  }

  /// Modo "congelar": todos os blocos da tela ficam estáveis e vão para a
  /// fila, mesmo os que apareceram há menos de N frames.
  void congelar() {
    if (_descartado) return;
    _estabilizador.estabilizarTodos();
    _agendarEstaveis();
    _avisar();
  }

  /// Troca o idioma de destino. As traduções antigas saem da tela, mas
  /// ficam no cache (a chave tem o destino): voltar ao idioma anterior não
  /// chama o nativo.
  void mudarDestino(String destino) {
    if (_descartado || destino == _destino) return;
    _destino = destino;
    _fila.limpar();
    _estados.clear();
    _origensSemModelo.clear();
    _erroDoDownload = null;
    _agendarEstaveis();
    _avisar();
  }

  /// Baixa os modelos que faltam para os pares da tela, um par por vez.
  ///
  /// Sem [permitirDadosMoveis], o download só acontece em Wi-Fi. No fim, os
  /// blocos que esperavam o modelo voltam para a fila.
  Future<void> baixarModelos({required bool permitirDadosMoveis}) async {
    if (_descartado || _baixando || _origensSemModelo.isEmpty) return;
    final destino = _destino;
    _baixando = true;
    _erroDoDownload = null;
    _avisar();
    try {
      for (final origem in _origensSemModelo.toList()) {
        await _servico.baixarModelos(
          origem,
          destino,
          permitirDadosMoveis: permitirDadosMoveis,
        );
        _origensSemModelo.remove(origem);
      }
    } catch (erro) {
      _erroDoDownload = '$erro';
    } finally {
      _baixando = false;
      _modelos.clear();
    }
    if (_descartado) return;
    _estados.removeWhere(
      (_, e) => e.situacao == SituacaoDaTraducao.faltaModelo,
    );
    _agendarEstaveis();
    _avisar();
  }

  /// Para de avisar e de chamar o nativo. Os pedidos em andamento terminam,
  /// mas o resultado só vai para o cache.
  void descartar() {
    _descartado = true;
    _fila.limpar();
  }

  void _agendarEstaveis() {
    final vivos = <int>{};
    for (final b in _estabilizador.blocos) {
      vivos.add(b.id);
      if (!b.estavel) continue;
      final texto = normalizarTexto(b.bloco.texto);
      if (texto.isEmpty) continue;
      final estado = _estados.putIfAbsent(b.id, _EstadoDoBloco.new);
      if (estado.texto == texto) continue;
      estado
        ..texto = texto
        ..situacao = SituacaoDaTraducao.pendente;
      final textoDoFrame = _textoDoFrame;
      // Um pedido do texto anterior pode estar rodando. A fila põe este
      // depois dele, e o resultado antigo é ignorado (veja `vale`).
      _fila.agendar(b.id, () => _resolver(b.id, texto, textoDoFrame));
    }
    _estados.removeWhere((id, _) => !vivos.contains(id));
    _fila.manterSo(vivos);
  }

  Future<void> _resolver(int id, String texto, String textoDoFrame) async {
    final destino = _destino;
    bool vale() =>
        !_descartado && _destino == destino && _estados[id]?.texto == texto;

    try {
      final origem = await _decidirIdioma(texto, textoDoFrame);
      if (!vale()) return;
      final estado = _estados[id]!..idioma = origem;
      if (origem == null) {
        estado.situacao = SituacaoDaTraducao.idiomaIndefinido;
        return _avisar();
      }
      if (origem == destino) {
        estado.situacao = SituacaoDaTraducao.mesmoIdioma;
        return _avisar();
      }

      var traducao = _cache.buscar(texto, origem: origem, destino: destino);
      if (traducao == null) {
        if (!await _modelosProntos(origem, destino)) {
          if (!vale()) return;
          _origensSemModelo.add(origem);
          estado.situacao = SituacaoDaTraducao.faltaModelo;
          return _avisar();
        }
        traducao = await _servico.traduzir(
          texto,
          origem: origem,
          destino: destino,
        );
        // Guarda mesmo se o bloco sumiu: o texto pode voltar.
        _cache.guardar(texto, traducao, origem: origem, destino: destino);
      }
      if (!vale()) return;
      estado
        ..traducao = traducao
        ..situacao = SituacaoDaTraducao.traduzido;
      _avisar();
    } catch (_) {
      if (!vale()) return;
      _estados[id]!.situacao = SituacaoDaTraducao.falhou;
      _avisar();
    }
  }

  Future<String?> _decidirIdioma(String texto, String textoDoFrame) async {
    final suportados = await (_suportados ??= _servico.idiomasDeTraducao());
    if (decisor.textoSuficiente(texto)) {
      return decisor.escolher(
        await _identificar(texto),
        suportados: suportados,
      );
    }
    if (textoDoFrame.isNotEmpty && textoDoFrame != texto) {
      final doFrame = decisor.escolher(
        await _identificar(textoDoFrame),
        suportados: suportados,
      );
      if (doFrame != null) return doFrame;
    }
    return decisor.escolher(await _identificar(texto), suportados: suportados);
  }

  Future<List<IdiomaIdentificado>> _identificar(String texto) async {
    final guardado = _idiomas.buscar(texto);
    if (guardado != null) return guardado;
    final candidatos = await _servico.identificarIdiomas(texto);
    _idiomas.guardar(texto, candidatos);
    return candidatos;
  }

  Future<bool> _modelosProntos(String origem, String destino) async {
    for (final idioma in [origem, destino]) {
      final pronto = _modelos[idioma] ??= await _servico.modeloBaixado(idioma);
      if (!pronto) return false;
    }
    return true;
  }

  void _avisar() {
    if (!_descartado) aoMudar?.call(quadro);
  }
}

final class _EstadoDoBloco {
  /// O texto normalizado do último pedido.
  String? texto;
  SituacaoDaTraducao situacao = SituacaoDaTraducao.pendente;
  String? idioma;
  String? traducao;
}
