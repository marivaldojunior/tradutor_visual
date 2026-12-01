## 0.6.0

- Fase 5 — modelos (ADR 0005): `RegraDeModelos` (`podeBaixar` com a rede e o espaço, e `podeApagar` com o inglês embutido e o aviso do destino), `EstadoDoAparelho`, `InformacoesDoAparelho` com fake, `listarModelos` e `formatarBytes`. `ServicoDeTraducao` ganha `modelosBaixados`, `baixarModelo` e `apagarModelo`.

## 0.5.0

- Fase 4 — multi-script (ADR 0004): enum `Escrita` (latina, chinesa, japonesa, coreana), `ContagemDeEscrita` pelas faixas do Unicode (o CJK pesa 3 letras) e `SeletorDeEscrita` (modo automático com sondagem e histerese, ou escrita fixa). `FrameDeTexto` ganha `escrita`, e `FonteDeFramesDeTexto` ganha `usarEscrita`. O `DecisorDeIdioma` dá peso ao CJK no `textoSuficiente`.

## 0.4.0

- Fase 3 — tradução: `EstabilizadorDeBlocos` (associação entre frames por IoU e texto parecido, N frames para ficar estável e tolerância de ausência), `CacheLru` e `CacheDeTraducoes` (chave origem, destino e texto normalizado), `FilaDeTarefas` (limite de chamadas ao nativo e descarte dos blocos que sumiram), `DecisorDeIdioma` (limite de confiança, `und`, formas romanizadas, bloco ou frame) e `TradutorAoVivo`, que liga as partes. Interface `ServicoDeTraducao` com fake. `Retangulo` ganha `iou` e `interpolar`. `ControleDaCamera` ganha `capturarPreview` (modo "congelar").

## 0.3.0

- Fase 2 — coordenadas: o `ConversorDeCoordenadas` cobre as rotações 0/90/180/270, o espelho da câmera frontal e os modos FILL_CENTER e FIT_CENTER. O `FrameDeTexto` carrega o tamanho bruto, a rotação e a lente de cada frame. Novos tipos: `Ponto`, `RotacaoDaImagem`, `ModoDeEscala`, `LenteDaCamera` e `ControleDaCamera`.

## 0.2.0

- Fase 1 — OCR ao vivo: blocos de texto do OCR latino desenhados sobre o preview, com a conversão de coordenadas (FILL_CENTER) no Dart.

## 0.1.0

- Fase 0: estrutura inicial.
