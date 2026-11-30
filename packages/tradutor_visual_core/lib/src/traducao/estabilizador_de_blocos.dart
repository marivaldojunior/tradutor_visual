import '../camera/controle_da_camera.dart';
import '../coordenadas/rotacao_da_imagem.dart';
import '../texto/bloco_de_texto.dart';
import '../texto/fonte_de_frames.dart';
import 'similaridade_de_texto.dart';

/// Um bloco de texto acompanhado entre os frames.
final class BlocoRastreado {
  const BlocoRastreado({
    required this.id,
    required this.bloco,
    required this.quadrosVistos,
    required this.quadrosAusente,
    required this.estavel,
  });

  /// Igual em todos os frames em que o bloco aparece. A tradução fica presa
  /// a este id, e não à posição na lista do OCR (que muda a cada frame).
  final int id;

  /// O texto do último frame e a caixa suavizada, no referencial em pé.
  final BlocoDeTexto bloco;

  /// Quantos frames tiveram este bloco desde que ele apareceu.
  final int quadrosVistos;

  /// Quantos frames seguidos vieram sem este bloco. 0 = está no último
  /// frame.
  final int quadrosAusente;

  /// Visto em frames suficientes para traduzir e desenhar a tradução.
  final bool estavel;

  bool get presente => quadrosAusente == 0;

  BlocoRastreado _copiar({
    BlocoDeTexto? bloco,
    int? quadrosVistos,
    int? quadrosAusente,
    bool? estavel,
  }) => BlocoRastreado(
    id: id,
    bloco: bloco ?? this.bloco,
    quadrosVistos: quadrosVistos ?? this.quadrosVistos,
    quadrosAusente: quadrosAusente ?? this.quadrosAusente,
    estavel: estavel ?? this.estavel,
  );
}

/// Associa os blocos do OCR entre frames, para o texto traduzido não piscar.
///
/// O problema: o OCR de cada frame é independente. O mesmo texto chega com
/// a caixa alguns pixels ao lado, com uma letra trocada, ou some num frame
/// (borrão, reflexo) e volta no seguinte. Sem esta classe, a tradução
/// apareceria e sumiria várias vezes por segundo.
///
/// Regras:
/// 1. **Associação.** Um bloco novo continua um bloco antigo quando as
///    caixas se sobrepõem (IoU) e os textos se parecem
///    ([similaridadeDeTexto]). Os pares com a maior soma ganham primeiro
///    (guloso). Assim 2 blocos vizinhos não trocam de id.
/// 2. **Estabilidade.** Um bloco só fica estável depois de
///    [quadrosParaEstabilizar] frames. Um reflexo de 1 frame não chega ao
///    tradutor.
/// 3. **Tolerância.** Um bloco que some continua na lista por
///    [toleranciaDeAusencia] frames, com a última caixa. Se ele volta nesse
///    prazo, mantém o id e a tradução.
/// 4. **Suavização.** A caixa nova é uma média entre a antiga e a do frame
///    ([suavizacao]). O tremor da mão não faz a tradução tremer.
///
/// Por que o referencial em pé, e não a tela: as caixas do ML Kit já chegam
/// nele, e ele não muda com o tamanho do widget nem com o FILL/FIT. Na tela,
/// trocar o modo do preview mudaria todas as caixas e quebraria a
/// associação. A conversão para a tela fica no pintor, como na Fase 2.
///
/// Por que contar frames, e não tempo: o teste fica determinístico, e a
/// regra acompanha o OCR. Com o OCR a 5–15 frames por segundo, 3 frames
/// dão de 0,2 s a 0,6 s.
final class EstabilizadorDeBlocos {
  EstabilizadorDeBlocos({
    this.quadrosParaEstabilizar = 3,
    this.toleranciaDeAusencia = 4,
    this.iouMinimo = 0.3,
    this.similaridadeMinima = 0.5,
    this.similaridadeDeTextoIgual = 0.9,
    this.suavizacao = 0.5,
  });

  final int quadrosParaEstabilizar;
  final int toleranciaDeAusencia;

  /// IoU mínimo para associar 2 caixas com textos só parecidos. 0,3 aceita
  /// o tremor da mão e um zoom pequeno. Abaixo disso, 2 linhas vizinhas de
  /// um cardápio começam a se confundir.
  final double iouMinimo;

  /// Semelhança mínima de texto junto com o [iouMinimo]. 0,5 aceita os
  /// erros de OCR de algumas letras, mas separa 2 pratos diferentes na
  /// mesma posição (o usuário mudou de página).
  final double similaridadeMinima;

  /// Com o texto quase igual, basta uma sobreposição qualquer: a câmera
  /// andou rápido, mas é o mesmo bloco.
  final double similaridadeDeTextoIgual;

  /// Peso da caixa nova na média (0 a 1). 0,5 corta metade do tremor e
  /// segue um movimento real em 2 ou 3 frames. Mais perto de 0 treme menos,
  /// mas a tradução fica para trás quando a câmera anda.
  final double suavizacao;

  var _blocos = <BlocoRastreado>[];
  var _proximoId = 0;
  _Referencial? _referencial;

  /// Os blocos acompanhados agora: os presentes e os ausentes dentro da
  /// tolerância.
  List<BlocoRastreado> get blocos => List.unmodifiable(_blocos);

  /// Recebe o frame seguinte e devolve a lista nova.
  ///
  /// Quando a rotação, a lente ou o tamanho da imagem mudam, a lista
  /// recomeça: as caixas antigas estão em outro referencial, e o IoU entre
  /// elas não tem sentido.
  List<BlocoRastreado> atualizar(FrameDeTexto frame) {
    final referencial = _Referencial.de(frame);
    if (referencial != _referencial) {
      _referencial = referencial;
      _blocos = [];
    }

    final novos = frame.blocos;
    final pares = <_Par>[];
    for (var i = 0; i < _blocos.length; i++) {
      for (var j = 0; j < novos.length; j++) {
        final par = _avaliar(i, _blocos[i].bloco, j, novos[j]);
        if (par != null) pares.add(par);
      }
    }
    pares.sort((a, b) => b.nota.compareTo(a.nota));

    final antigosUsados = <int>{};
    final novosUsados = <int>{};
    final resultado = <BlocoRastreado>[];
    for (final par in pares) {
      if (antigosUsados.contains(par.antigo) ||
          novosUsados.contains(par.novo)) {
        continue;
      }
      antigosUsados.add(par.antigo);
      novosUsados.add(par.novo);
      final antigo = _blocos[par.antigo];
      final novo = novos[par.novo];
      final vistos = antigo.quadrosVistos + 1;
      resultado.add(
        antigo._copiar(
          bloco: BlocoDeTexto(
            texto: novo.texto,
            retangulo: antigo.bloco.retangulo.interpolar(
              novo.retangulo,
              suavizacao,
            ),
            idioma: novo.idioma,
          ),
          quadrosVistos: vistos,
          quadrosAusente: 0,
          // Histerese: depois de estável, o bloco não volta a instável.
          estavel: antigo.estavel || vistos >= quadrosParaEstabilizar,
        ),
      );
    }

    for (var i = 0; i < _blocos.length; i++) {
      if (antigosUsados.contains(i)) continue;
      final ausente = _blocos[i].quadrosAusente + 1;
      if (ausente <= toleranciaDeAusencia) {
        resultado.add(_blocos[i]._copiar(quadrosAusente: ausente));
      }
    }

    for (var j = 0; j < novos.length; j++) {
      if (novosUsados.contains(j)) continue;
      resultado.add(
        BlocoRastreado(
          id: _proximoId++,
          bloco: novos[j],
          quadrosVistos: 1,
          quadrosAusente: 0,
          estavel: quadrosParaEstabilizar <= 1,
        ),
      );
    }

    // Ordem de leitura (de cima para baixo), para a fila traduzir primeiro
    // o que o usuário lê primeiro.
    resultado.sort(
      (a, b) => a.bloco.retangulo.topo.compareTo(b.bloco.retangulo.topo),
    );
    _blocos = resultado;
    return blocos;
  }

  /// Marca todos os blocos como estáveis. O modo "congelar" usa isto: o
  /// usuário parou a câmera e quer a tradução de tudo o que vê.
  List<BlocoRastreado> estabilizarTodos() {
    _blocos = [for (final b in _blocos) b._copiar(estavel: true)];
    return blocos;
  }

  void limpar() {
    _blocos = [];
    _referencial = null;
  }

  _Par? _avaliar(int i, BlocoDeTexto antigo, int j, BlocoDeTexto novo) {
    // O IoU vem primeiro porque é barato. A distância de edição só roda
    // para as caixas que se tocam.
    final iou = antigo.retangulo.iou(novo.retangulo);
    if (iou == 0) return null;
    final texto = similaridadeDeTexto(antigo.texto, novo.texto);
    final associa =
        (iou >= iouMinimo && texto >= similaridadeMinima) ||
        texto >= similaridadeDeTextoIgual;
    return associa ? _Par(i, j, iou + texto) : null;
  }
}

final class _Par {
  const _Par(this.antigo, this.novo, this.nota);

  final int antigo;
  final int novo;
  final double nota;
}

/// O que define o referencial das caixas de um frame.
final class _Referencial {
  const _Referencial(this.largura, this.altura, this.rotacao, this.lente);

  factory _Referencial.de(FrameDeTexto f) =>
      _Referencial(f.larguraEmPe, f.alturaEmPe, f.rotacao, f.lente);

  final double largura;
  final double altura;

  /// A rotação entra mesmo quando o tamanho não muda: de 0° para 180°
  /// (paisagem para paisagem invertida), cada caixa vai para o lado oposto.
  final RotacaoDaImagem rotacao;
  final LenteDaCamera lente;

  @override
  bool operator ==(Object other) =>
      other is _Referencial &&
      other.largura == largura &&
      other.altura == altura &&
      other.rotacao == rotacao &&
      other.lente == lente;

  @override
  int get hashCode => Object.hash(largura, altura, rotacao, lente);
}
