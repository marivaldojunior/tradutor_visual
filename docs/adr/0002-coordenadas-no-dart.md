# ADR 0002 — A conta de coordenadas fica no Dart puro, com os fatos crus de cada frame

- **Status:** aceito
- **Data:** 2026-11-29

## Contexto

A Fase 2 desenha as caixas do OCR no lugar certo em retrato, paisagem, paisagem invertida e na câmera frontal. O preview e a análise usam referenciais diferentes:

- O buffer do sensor chega "deitado". O CameraX não gira os pixels: ele informa a `rotationDegrees` de cada frame.
- O ML Kit recebe essa rotação e devolve as caixas na imagem "em pé".
- O `PreviewView` gira, espelha (só a frontal) e escala o preview na tela, com `FILL_CENTER` (crop) ou `FIT_CENTER` (faixas vazias).
- O overlay é um `CustomPaint` do Flutter, em pixels lógicos, sobre um PlatformView.

A `FlutterActivity` declara `configChanges="orientation|screenSize|..."`. Por isso ela não é recriada ao girar, e os use cases mantêm o `targetRotation` antigo se ninguém o atualizar.

A pergunta: onde a conta "caixa do ML Kit → retângulo na tela" fica, e quais dados o Kotlin envia?

## Decisão

1. O Kotlin envia só os fatos crus de cada frame: o tamanho bruto do buffer, a `rotationDegrees`, a lente do vínculo e a resolução do Preview. Ele não troca a largura com a altura e não converte coordenadas.
2. A conta fica no `ConversorDeCoordenadas` do pacote `_core` (Dart puro). Ele repete a ordem do `PreviewView`: girar (bruto → em pé), espelhar o X da imagem em pé, e escalar e centralizar (`FILL_CENTER` ou `FIT_CENTER`).
3. A rotação e a lente viajam **com cada frame**, e não como um estado global. O OCR termina cada frame com atraso. Na troca de lente ou no giro, um estado global descreveria o frame errado.
4. O Kotlin atualiza o `targetRotation` do Preview e da ImageAnalysis com um `DisplayListener`. O overlay é desenhado no referencial do display, então a rotação certa é a do display. O `DisplayListener` também recebe o giro de 180° (paisagem → paisagem invertida), que não gera `onConfigurationChanged`.
5. O Dart escolhe o modo do preview e manda o mesmo valor para o `PreviewView`. O pintor usa esse valor na conta.

## Alternativas descartadas

- **`MlKitAnalyzer` com `COORDINATE_SYSTEM_VIEW_REFERENCED`** (`camera-mlkit-vision`): o CameraX devolve as caixas já em pixels do `PreviewView`. Descartado porque:
  - quebra a regra do ADR 0001 (o Kotlin só entrega dados crus);
  - exige o `LifecycleCameraController`, e o `CameraController` deste projeto é uma cópia genérica usada também pelos apps 3 e 4;
  - entrega pixels físicos do `PreviewView`, e o overlay do Flutter usa pixels lógicos;
  - a conta só roda no aparelho, sem testes em tabela.
- **`ViewPort` + `UseCaseGroup`**: o CameraX calcula o `cropRect` de cada use case para todos mostrarem a mesma área do `PreviewView`. Descartado porque o ML Kit ignora o `cropRect` e processa o buffer inteiro. A conta ainda seria necessária, agora com o deslocamento do crop. O `ViewPort` também depende do tamanho do `PreviewView`, que muda ao girar, e exige um novo vínculo. A mesma proporção (4:3) nos 2 streams resolve o problema com menos peças.
- **`OrientationEventListener` (ou o `RotationProvider` do `camera-view`)**: segue o acelerômetro, e não o display. Ele muda antes de o display girar e muda com a rotação automática desligada. Nos 2 casos, o frame fica girado em relação à tela. Ele serve para apps que travam a tela em retrato e querem a foto na orientação física.
- **Passar rotação 0 ao ML Kit, para receber caixas brutas**: o reconhecedor lê o texto deitado e erra muito mais.
- **Fazer a conta dentro do `CustomPainter`**: funciona, mas mistura a regra com o desenho e só pode ser testada com widgets.

## Consequências

- Os testes em tabela do `_core` cobrem as 4 rotações, com e sem espelho, nos 2 modos (`dart test`, sem aparelho).
- O modo de depuração (flavor `dev`) desenha a grade e os 4 cantos do buffer bruto, para conferir o alinhamento no aparelho. Em `FIT_CENTER`, o contorno da grade precisa coincidir com a borda da imagem do preview.
- Pré-requisito que continua valendo: o preview e a análise têm a mesma proporção (4:3). Se uma fase mudar isso, a conta precisa de um passo de crop entre os 2 streams.
- Se o `scaleType` do `PreviewView` mudar no Kotlin sem passar pelo Dart, as caixas ficam erradas. Por isso o modo só muda pelo `ControleDaCamera`.
- Por um frame, logo depois de girar, o tamanho da tela já é o novo e a rotação do frame ainda é a antiga. O frame seguinte corrige o desenho.

## Fontes

- CameraX, rotação: https://developer.android.com/media/camera/camerax/orientation-rotation
- `ImageInfo.getRotationDegrees` e `PreviewView.ScaleType`/`ImplementationMode`, na referência do `androidx.camera`.
