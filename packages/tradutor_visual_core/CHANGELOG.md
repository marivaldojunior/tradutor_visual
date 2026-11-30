## 0.4.0

- Fase 3 — tradução: `EstabilizadorDeBlocos` (associação entre frames por IoU e texto parecido, N frames para ficar estável e tolerância de ausência), `CacheLru` e `CacheDeTraducoes` (chave origem, destino e texto normalizado), `FilaDeTarefas` (limite de chamadas ao nativo e descarte dos blocos que sumiram), `DecisorDeIdioma` (limite de confiança, `und`, formas romanizadas, bloco ou frame) e `TradutorAoVivo`, que liga as partes. Interface `ServicoDeTraducao` com fake. `Retangulo` ganha `iou` e `interpolar`. `ControleDaCamera` ganha `capturarPreview` (modo "congelar").

## 0.3.0

- Fase 2 — coordenadas: o `ConversorDeCoordenadas` cobre as rotações 0/90/180/270, o espelho da câmera frontal e os modos FILL_CENTER e FIT_CENTER. O `FrameDeTexto` carrega o tamanho bruto, a rotação e a lente de cada frame. Novos tipos: `Ponto`, `RotacaoDaImagem`, `ModoDeEscala`, `LenteDaCamera` e `ControleDaCamera`.

## 0.2.0

- Fase 1 — OCR ao vivo: blocos de texto do OCR latino desenhados sobre o preview, com a conversão de coordenadas (FILL_CENTER) no Dart.

## 0.1.0

- Fase 0: estrutura inicial.
