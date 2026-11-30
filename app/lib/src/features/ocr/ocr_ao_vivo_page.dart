import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradutor_visual_core/tradutor_visual_core.dart';
import 'package:tradutor_visual_native/tradutor_visual_native.dart';

import '../../providers.dart';
import '../traducao/idioma_de_destino.dart';
import '../traducao/modo_de_escrita.dart';
import '../traducao/pintor_de_traducoes.dart';
import '../traducao/traducao_ao_vivo.dart';
import 'configuracao_da_camera.dart';
import 'depuracao_do_overlay.dart';

/// Tradutor ao vivo. O preview nativo fica embaixo, e um `CustomPaint`
/// desenha a tradução de cada bloco no lugar do texto original.
///
/// Fase 2: troca de lente, modo do preview (FILL/FIT) e modo de depuração.
/// Fase 3: idioma de destino, tradução no lugar do original, download dos
/// modelos e modo "congelar".
class OcrAoVivoPage extends ConsumerStatefulWidget {
  /// [preview] existe para os testes: o `AndroidView` real não roda no
  /// ambiente de teste do Flutter.
  const OcrAoVivoPage({super.key, this.preview = const CameraPreviewNativa()});

  final Widget preview;

  @override
  ConsumerState<OcrAoVivoPage> createState() => _OcrAoVivoPageState();
}

class _OcrAoVivoPageState extends ConsumerState<OcrAoVivoPage> {
  /// O tamanho do preview no momento de congelar. Veja [_congelado].
  Size? _tamanhoCongelado;
  Size _tamanhoAtual = Size.zero;

  @override
  void initState() {
    super.initState();
    ref.read(configuracaoDaCameraProvider.notifier).sincronizar();
  }

  void _congelar() {
    _tamanhoCongelado = _tamanhoAtual;
    ref.read(traducaoAoVivoProvider.notifier).congelar();
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(traducaoAoVivoProvider);
    final traducao = ref.read(traducaoAoVivoProvider.notifier);
    final quadro = estado.quadro;
    final config = ref.watch(configuracaoDaCameraProvider);
    final notifier = ref.read(configuracaoDaCameraProvider.notifier);
    final ferramentas = ref.watch(ambienteProvider).ferramentasDeDepuracao;
    final depurando = ferramentas && config.depuracao;
    final destino = ref.watch(idiomaDeDestinoProvider);
    final congelado = estado.congelado;
    final preencher = config.modoDeEscala == ModoDeEscala.preencherCentro;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tradutor ao vivo'),
        actions: [
          _SeletorDeEscrita(
            modo: ref.watch(modoDeEscritaProvider),
            atual: estado.escrita,
            aoEscolher: ref.read(modoDeEscritaProvider.notifier).escolher,
          ),
          _SeletorDeIdioma(
            destino: destino,
            aoEscolher: ref.read(idiomaDeDestinoProvider.notifier).escolher,
          ),
          // Congelado, a imagem é uma cópia do preview. Trocar a lente ou o
          // modo mudaria o preview por baixo, e o desenho não acompanharia.
          IconButton(
            tooltip: config.lente == LenteDaCamera.traseira
                ? 'Usar a câmera frontal'
                : 'Usar a câmera traseira',
            icon: const Icon(Icons.cameraswitch_outlined),
            onPressed: congelado ? null : notifier.alternarLente,
          ),
          IconButton(
            tooltip: preencher
                ? 'Mostrar a imagem inteira (FIT_CENTER)'
                : 'Preencher a tela (FILL_CENTER)',
            icon: Icon(
              preencher ? Icons.fit_screen_outlined : Icons.fullscreen,
            ),
            onPressed: congelado ? null : notifier.alternarModoDeEscala,
          ),
          if (ferramentas)
            IconButton(
              tooltip: config.depuracao
                  ? 'Desligar a depuração'
                  : 'Ligar a depuração',
              icon: Icon(config.depuracao ? Icons.grid_off : Icons.grid_on),
              onPressed: notifier.alternarDepuracao,
            ),
        ],
      ),
      // O LayoutBuilder dá o tamanho do preview para o painel. Os pintores
      // recebem o mesmo tamanho em `paint`.
      body: LayoutBuilder(
        builder: (context, restricoes) {
          _tamanhoAtual = restricoes.biggest;
          final camadas = [
            // IgnorePointer: o overlay não pode roubar os toques do preview.
            IgnorePointer(
              child: CustomPaint(
                painter: PintorDeTraducoes(
                  quadro: quadro,
                  modo: config.modoDeEscala,
                ),
              ),
            ),
            if (depurando)
              IgnorePointer(
                child: CustomPaint(
                  painter: PintorDeDepuracao(
                    frame: quadro.frame,
                    modo: config.modoDeEscala,
                  ),
                ),
              ),
          ];
          return Stack(
            fit: StackFit.expand,
            children: [
              widget.preview,
              if (congelado)
                _congelado(estado.imagemCongelada, config.modoDeEscala, camadas)
              else
                ...camadas,
              if (depurando)
                Positioned(
                  top: 8,
                  left: 8,
                  right: 8,
                  child: IgnorePointer(
                    child: PainelDeDepuracao(
                      frame: quadro.frame,
                      modo: config.modoDeEscala,
                      tamanhoDoPreview: restricoes.biggest,
                    ),
                  ),
                ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 24,
                child: _PainelInferior(
                  estado: estado,
                  mostrarMotivoDaEscrita: depurando,
                  aoCongelar: _congelar,
                  aoVoltar: traducao.voltarAoVivo,
                  aoBaixar: traducao.baixarModelos,
                  aoPermitirDadosMoveis: traducao.permitirDadosMoveis,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// A imagem copiada do preview e as camadas do overlay, presas ao
  /// tamanho do momento de congelar.
  ///
  /// O `FittedBox` escala a imagem e o desenho juntos. Se a tela gira
  /// congelada, os 2 continuam alinhados, só menores. Sem isso, o pintor
  /// faria a conta com o tamanho novo, e a imagem copiada continuaria com
  /// o enquadramento antigo.
  ///
  /// O encaixe da imagem segue o modo do preview: em FIT_CENTER, o
  /// `getBitmap()` pode devolver só a área da imagem, sem as faixas.
  /// `contain` centraliza do mesmo jeito que o `PreviewView`.
  Widget _congelado(
    Uint8List? imagem,
    ModoDeEscala modo,
    List<Widget> camadas,
  ) {
    final tamanho = _tamanhoCongelado ?? _tamanhoAtual;
    return ColoredBox(
      color: Colors.black,
      child: FittedBox(
        child: SizedBox.fromSize(
          size: tamanho,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (imagem != null)
                Image.memory(
                  imagem,
                  fit: modo == ModoDeEscala.preencherCentro
                      ? BoxFit.cover
                      : BoxFit.contain,
                  gaplessPlayback: true,
                ),
              ...camadas,
            ],
          ),
        ),
      ),
    );
  }
}

/// O modelo do OCR: automático ou uma escrita fixa (Fase 4).
///
/// O botão mostra a escrita **em uso**, e não só a escolha: no modo
/// automático, o símbolo muda quando o seletor troca de modelo.
class _SeletorDeEscrita extends StatelessWidget {
  const _SeletorDeEscrita({
    required this.modo,
    required this.atual,
    required this.aoEscolher,
  });

  final ModoDeEscrita modo;
  final Escrita atual;
  final ValueChanged<ModoDeEscrita> aoEscolher;

  @override
  Widget build(BuildContext context) => PopupMenuButton<ModoDeEscrita>(
    tooltip: 'Escrita do texto: ${nomeDoModo(modo)}',
    initialValue: modo,
    onSelected: aoEscolher,
    itemBuilder: (_) => [
      for (final opcao in opcoesDeEscrita)
        PopupMenuItem(value: opcao, child: Text(nomeDoModo(opcao))),
    ],
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (modo is EscritaAutomatica)
            const Icon(Icons.auto_awesome, size: 16),
          const SizedBox(width: 2),
          Text(simboloDaEscrita(atual)),
        ],
      ),
    ),
  );
}

class _SeletorDeIdioma extends StatelessWidget {
  const _SeletorDeIdioma({required this.destino, required this.aoEscolher});

  final String destino;
  final ValueChanged<String> aoEscolher;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: 'Idioma de destino',
    initialValue: destino,
    onSelected: aoEscolher,
    itemBuilder: (_) => [
      for (final MapEntry(key: codigo, value: nome) in idiomasDeDestino.entries)
        PopupMenuItem(value: codigo, child: Text(nome)),
    ],
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.translate),
          const SizedBox(width: 4),
          Text(destino.toUpperCase()),
        ],
      ),
    ),
  );
}

/// Estado da tradução, o aviso de download e o botão de congelar.
class _PainelInferior extends StatelessWidget {
  const _PainelInferior({
    required this.estado,
    required this.mostrarMotivoDaEscrita,
    required this.aoCongelar,
    required this.aoVoltar,
    required this.aoBaixar,
    required this.aoPermitirDadosMoveis,
  });

  final EstadoDaTraducaoAoVivo estado;

  /// Na depuração, o painel mostra por que o seletor escolheu a escrita.
  final bool mostrarMotivoDaEscrita;
  final VoidCallback aoCongelar;
  final VoidCallback aoVoltar;
  final VoidCallback aoBaixar;
  final ValueChanged<bool> aoPermitirDadosMoveis;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final quadro = estado.quadro;
    final faltaModelo =
        quadro.origensSemModelo.isNotEmpty || quadro.baixandoModelos;
    return Card(
      color: tema.colorScheme.surface.withValues(alpha: 0.92),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (faltaModelo) ...[
              _AvisoDeDownload(
                estado: estado,
                aoBaixar: aoBaixar,
                aoPermitirDadosMoveis: aoPermitirDadosMoveis,
              ),
              const Divider(),
            ],
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_resumo(estado), maxLines: 2),
                      Text(
                        mostrarMotivoDaEscrita
                            ? 'Escrita ${estado.escrita.nome}: '
                                  '${estado.motivoDaEscrita}'
                            : 'Escrita ${estado.escrita.nome}',
                        style: tema.textTheme.bodySmall,
                        maxLines: 2,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (estado.congelado)
                  FilledButton.icon(
                    onPressed: aoVoltar,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Voltar ao vivo'),
                  )
                else
                  FilledButton.tonalIcon(
                    onPressed: aoCongelar,
                    icon: const Icon(Icons.pause),
                    label: const Text('Congelar'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _resumo(EstadoDaTraducaoAoVivo estado) {
    final quadro = estado.quadro;
    final presentes = quadro.blocos.length;
    if (presentes == 0) {
      return estado.congelado
          ? 'Imagem congelada, sem texto.'
          : 'Aponte a câmera para um texto.';
    }
    final prefixo = estado.congelado ? 'Congelado · ' : '';
    return '$prefixo$presentes blocos · ${quadro.traduzidos} traduzidos '
        'para ${nomeDoIdioma(quadro.destino).toLowerCase()}';
  }
}

/// Pede o download dos modelos que faltam.
///
/// Regra: o download nunca começa sozinho. Cada modelo tem cerca de 30 MB,
/// e o padrão é só Wi-Fi. O usuário pode liberar os dados móveis. O ML Kit
/// não informa o progresso, então a barra é indeterminada.
class _AvisoDeDownload extends StatelessWidget {
  const _AvisoDeDownload({
    required this.estado,
    required this.aoBaixar,
    required this.aoPermitirDadosMoveis,
  });

  final EstadoDaTraducaoAoVivo estado;
  final VoidCallback aoBaixar;
  final ValueChanged<bool> aoPermitirDadosMoveis;

  @override
  Widget build(BuildContext context) {
    final quadro = estado.quadro;
    final origens = quadro.origensSemModelo
        .map((c) => nomeDoIdioma(c).toLowerCase())
        .join(', ');
    final destino = nomeDoIdioma(quadro.destino).toLowerCase();
    final erro = quadro.erroDoDownload;

    if (quadro.baixandoModelos) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            estado.permitirDadosMoveis
                ? 'Baixando os modelos…'
                : 'Baixando os modelos… Sem Wi-Fi, o download espera a rede.',
          ),
          const SizedBox(height: 8),
          const LinearProgressIndicator(),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Para traduzir do $origens para o $destino, baixe os modelos '
          '(cerca de 30 MB por idioma).',
        ),
        if (erro != null)
          Text(
            'O download falhou: $erro',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('Usar os dados móveis'),
          value: estado.permitirDadosMoveis,
          onChanged: aoPermitirDadosMoveis,
        ),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: aoBaixar,
            icon: const Icon(Icons.download),
            label: const Text('Baixar'),
          ),
        ),
      ],
    );
  }
}
