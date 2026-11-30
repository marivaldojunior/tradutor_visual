# ADR 0004 — Multi-script: escolha automática do modelo do OCR pela escrita

- **Status:** aceito
- **Data:** 2026-11-30

## Contexto

Até a Fase 3, o app só lia o alfabeto latino. Um cardápio em chinês, japonês ou coreano não aparecia na tela, porque o reconhecedor latino do ML Kit não lê ideogramas, kana nem hangul.

O ML Kit tem 1 reconhecedor por escrita: latino, chinês, japonês, coreano e devanágari. Os reconhecedores CJK também leem o alfabeto latino. Não existe um reconhecedor "universal": o app precisa escolher um modelo para cada frame.

A decisão tem 4 partes: como os modelos entram no app, como o app descobre a escrita, onde a regra fica e como o app evita que o texto da tela pisque.

## Decisão

1. **Os modelos chinês, japonês e coreano vão dentro do APK.**
   - Dependências `text-recognition-chinese`, `-japanese` e `-korean`, versão 16.0.1, a mesma do latino.
   - O devanágari ficou fora: o plano do app fala de cardápios e placas do Leste Asiático.
   - O Kotlin cria cada `TextRecognizer` na primeira vez que o Dart pede a escrita e guarda o reconhecedor num mapa. O `fechar()` libera todos.
2. **A escrita sai das faixas do Unicode, e não do Language ID.**
   - `ContagemDeEscrita` conta as letras latinas, os ideogramas (Han), os kana (hiragana e katakana) e o hangul do texto do frame.
   - O hangul só existe no coreano, e o kana só existe no japonês. Um texto com pelo menos 10% de kana no CJK é japonês. Um texto só com ideogramas é chinês.
   - Um caractere CJK pesa 3 letras latinas. Sem o peso, "牛肉面 Beef" pareceria latino.
   - O Language ID continua a escolher o **idioma da tradução** (`DecisorDeIdioma`). A escrita só escolhe o **modelo do OCR**. O `DecisorDeIdioma` também passou a dar peso ao CJK: antes, um bloco chinês precisava de 20 ideogramas para usar o próprio idioma.
3. **Sondagem: o seletor pergunta a um modelo CJK quando o latino lê pouco.**
   - O reconhecedor latino diante de um cardápio chinês devolve quase nada, e esse "quase nada" não diz qual escrita a placa tem.
   - Depois de 8 frames seguidos com pouco texto latino, o `SeletorDeEscrita` pede **1 frame** a um modelo CJK, na ordem japonês → chinês → coreano. O japonês vem primeiro porque lê ideogramas **e** kana.
   - Se o frame da sondagem tiver texto CJK, a escrita troca na hora para a escrita que o texto mostra (o modelo japonês que lê só ideogramas troca para o chinês). Se não tiver, o seletor volta ao latino e sonda a próxima escrita mais tarde.
   - No sentido contrário, um modelo CJK lê o alfabeto latino. Quando o texto do frame fica latino, a escrita volta para o latino, que é mais rápido e mais preciso para o latino.
4. **A regra fica no Dart puro, e o Kotlin só troca o modelo.**
   - O `SeletorDeEscrita` (no `_core`) conta frames, sem relógio, e os testes simulam os frames.
   - O Kotlin recebe `usarEscrita` e informa em cada frame qual modelo leu o frame (`FrameDeTextoMsg.escrita`). A escrita é lida uma vez por frame: se o Dart trocar no meio do `process`, o frame sai com o modelo que de fato leu o texto.
   - O frame de sondagem e o frame atrasado de um modelo antigo **não vão para a tradução** (`DecisaoDeEscrita.usarFrame`). O texto deles não é o texto da escrita da tela.
   - O seletor fica no mesmo listener da tradução, e não num provider separado: com 2 listeners, a tradução poderia receber um frame de sondagem antes de o seletor marcar o frame.
5. **Histerese e escolha manual.**
   - A escrita só troca depois de 3 frames seguidos com outra escrita. Um frame com um erro do OCR não troca o modelo.
   - A troca pela sondagem é a exceção: a sondagem só acontece depois de 8 frames pobres, e esperar mais frames atrasaria a primeira tradução.
   - O usuário pode fixar a escrita no menu da barra (Automática, Latina, Chinesa, Japonesa, Coreana). Com a escrita fixa, o app não sonda. O botão mostra o símbolo da escrita em uso (Aa, 中, あ, 한).

## Alternativas descartadas

- **Modelos CJK pelo Google Play services** (`play-services-mlkit-text-recognition-chinese` e os outros). O APK ficaria menor, mas o modelo só chega depois de um download do Play services, e não funciona sem ele. A gestão de modelos é a Fase 5; lá, esta troca pode voltar.
- **Rodar os 4 reconhecedores em todo frame e ficar com o melhor texto.** Quadruplica o custo por frame. Com o `STRATEGY_KEEP_ONLY_LATEST`, a taxa de frames cairia para um quarto.
- **Language ID no texto do frame para escolher o modelo.** O texto que o modelo latino devolve de uma placa chinesa é lixo, e o Language ID desse lixo não diz nada. Em textos curtos, o Language ID também oscila mais que a contagem do Unicode.
- **Começar com um modelo CJK, que também lê o latino.** Funcionaria para as 2 escritas, mas o modelo latino é mais rápido e mais preciso para o latino, o caso mais comum.

## Consequências

- O APK cresce com os 3 modelos CJK. Medição no `app-dev-debug.apk`: os arquivos dos modelos CJK somam 2,78 MB, e os do latino com a parte comum somam 1,42 MB. O código nativo do OCR (`text-recognition-bundled-common`) é um só para as 4 escritas.
- A primeira troca para uma escrita cria o reconhecedor e pode atrasar 1 frame.
- Num texto misto (um cardápio chinês com os preços em latim), o CJK ganha pelo peso, e o modelo CJK também lê o latino.
- O app ainda não lê devanágari, árabe, cirílico nem tailandês. O ML Kit v2 não tem reconhecedor para árabe, cirílico nem tailandês.
- Os números de frames (8 para a sondagem, 3 para a troca) são um ponto de partida. Eles precisam de calibração com cardápios reais no aparelho.

## Referências

- ML Kit, Text Recognition v2: developers.google.com/ml-kit/vision/text-recognition/v2
- ML Kit, Android, escolha das bibliotecas por escrita: developers.google.com/ml-kit/vision/text-recognition/v2/android
- Unicode, Script property: unicode.org/reports/tr24
