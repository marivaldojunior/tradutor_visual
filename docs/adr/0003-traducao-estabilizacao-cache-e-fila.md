# ADR 0003 — Tradução: estabilização, cache e fila no Dart puro, e o download dos modelos por decisão do usuário

- **Status:** aceito
- **Data:** 2026-11-30

## Contexto

A Fase 3 desenha a tradução **no lugar** do texto original. O OCR roda em 5 a 15 frames por segundo, e cada frame é independente:

- O mesmo texto chega com a caixa alguns pixels ao lado, com uma letra trocada ("Café" e "Cafe"), ou some num frame (borrão, reflexo).
- O Language ID do ML Kit erra mais em textos curtos. "Menu" é inglês, francês, alemão e português.
- O ML Kit Translation roda no aparelho. Cada idioma tem um modelo de cerca de 30 MB, baixado sob demanda. Os modelos traduzem de e para o inglês: um par sem inglês passa pelo inglês, e a qualidade cai um pouco.
- O `Translator` segura o modelo na memória nativa e precisa de `close()`.

Sem regras, a tradução piscaria várias vezes por segundo, o app chamaria o nativo em todo frame, e um download de 30 MB poderia começar nos dados móveis sem o usuário saber.

As perguntas: onde a estabilização e o cache moram, como limitar as chamadas ao nativo, como decidir o idioma de origem, e quem decide o download.

## Decisão

1. **A estabilização mora no `_core` (Dart puro), no referencial em pé.** O `EstabilizadorDeBlocos` associa os blocos entre frames pelo IoU das caixas e pela semelhança do texto (distância de edição). Os pares com a maior soma ganham primeiro, para 2 blocos vizinhos não trocarem de id. Um bloco fica estável depois de 3 frames. Um bloco que some fica por 4 frames com a última caixa. A caixa é suavizada (média com peso 0,5).
   - O referencial em pé, e não a tela, porque as caixas do ML Kit já chegam nele, e ele não muda com o tamanho do widget nem com o FILL/FIT. A conversão para a tela continua no pintor (ADR 0002).
   - A lista recomeça quando a rotação, a lente ou o tamanho da imagem mudam. De 0° para 180°, o tamanho é o mesmo, mas cada caixa vai para o lado oposto.
   - Frames, e não tempo: o teste fica determinístico.
2. **Cache LRU em memória, com a chave `(origem, destino, texto normalizado)`.** A normalização junta as linhas e os espaços e mantém as maiúsculas ("US" e "us" têm traduções diferentes). O limite é 500 itens, abaixo de 1 MB. O cache vive num provider sem `autoDispose`. O idioma de cada texto também fica num LRU: o mesmo texto não passa 2 vezes pelo Language ID.
3. **Fila com no máximo 2 tarefas ao mesmo tempo, com uma chave por bloco.** A tarefa do bloco faz o Language ID e a tradução. A fila guarda só o pedido mais novo de cada bloco, e o `manterSo` tira da espera os blocos que sumiram. Uma tarefa que já começou termina (o `Future` do Pigeon não tem cancelamento), mas o resultado só vai para o cache: o bloco pode voltar.
4. **Language ID por bloco ou por frame.** O Kotlin devolve todos os candidatos (`identifyPossibleLanguages`, limite 0,01). O `DecisorDeIdioma` decide:
   - Um bloco com 20 letras ou mais usa o próprio texto. Um bloco curto usa o texto do frame inteiro, que tem mais contexto. Se o frame não decide, o bloco curto tenta o próprio texto.
   - O limite de confiança é 0,5, o padrão do `identifyLanguage`. Abaixo dele, o primeiro candidato de um texto curto muda entre os frames. É melhor não traduzir do que traduzir do idioma errado: o original continua visível.
   - `und` não traduz. As formas romanizadas (`ja-Latn`, `ru-Latn`...) também não: o modelo de tradução espera a escrita nativa. Um idioma que o tradutor não aceita também não traduz.
5. **O download dos modelos nunca começa sozinho.** O `traduzir` do Kotlin não chama `downloadModelIfNeeded()`. O Dart confere `modeloBaixado` antes. Se falta um modelo, a tela mostra um aviso com o tamanho (cerca de 30 MB por idioma), um interruptor "Usar os dados móveis" (desligado por padrão, `DownloadConditions.requireWifi()`) e o botão "Baixar". O ML Kit não informa o progresso, então a barra é indeterminada.
6. **O Kotlin guarda um cache de `Translator` por par (LRU de 3).** O par que sai do cache recebe `close()`. Se ele ainda tem uma chamada em andamento, o `close()` espera a última terminar. Tudo fecha no `onDetachedFromEngine`.
7. **Modo "congelar".** O Dart pausa a análise, marca todos os blocos como estáveis (para traduzir tudo o que o usuário vê) e pede ao Kotlin uma cópia do `PreviewView` (`getBitmap()`, em JPEG). A tela mostra a cópia com o overlay, presos ao tamanho do momento de congelar num `FittedBox`.

## Alternativas descartadas

- **Estabilizar na tela (pixels lógicos):** trocar o FILL/FIT ou girar mudaria todas as caixas, e a associação quebraria. O tamanho da tela também não existe no provider, só no pintor.
- **Estabilizar no Kotlin:** quebra a regra do ADR 0001 (o Kotlin entrega dados crus) e só roda no aparelho, sem testes em tabela.
- **Associar só pelo texto:** 2 linhas iguais de um cardápio ("R$ 12,00") trocariam de lugar. **Só pela posição:** uma página nova no mesmo lugar herdaria a tradução antiga.
- **Debounce por tempo em vez de contar frames:** o resultado depende do relógio, e o teste precisa de `fakeAsync`. Contar frames segue o ritmo do OCR.
- **Cache em disco (Drift):** as traduções valem durante o uso da câmera. Um banco traria migração e limpeza para pouco ganho. A Fase 5 pode rever isso.
- **Sem fila (uma chamada por bloco, todas juntas):** um cardápio novo mandaria 30 chamadas pela ponte, e o nativo não descarta as de blocos que já sumiram.
- **Language ID só por frame:** um cartaz com 2 idiomas teria um idioma só. **Só por bloco:** as palavras soltas ("Menu", "Café") ficariam sem idioma ou com o idioma errado.
- **`identifyLanguage` com o limite no Kotlin:** a regra ficaria fora do Dart e sem teste.
- **`downloadModelIfNeeded()` dentro do `traduzir`:** baixaria 30 MB em silêncio, talvez nos dados móveis.
- **`lifecycle.addObserver(translator)`**, como a documentação sugere: o plugin não tem um `Lifecycle` próprio, e o tradutor precisa viver entre as telas.
- **Congelar só pausando a análise:** o preview continua vivo, e a tradução congelada ficaria sobre outra cena. **Desvincular o Preview:** o `PreviewView` pode ficar preto, conforme o modo e o aparelho.

## Consequências

- O `_core` cobre a estabilização, o cache, a fila, o decisor e o fluxo inteiro com o `ServicoDeTraducaoFake` (`dart test`, sem aparelho).
- Os testes de widget usam fakes (`FonteDeFramesDeTextoFake`, `ControleDaCameraFake`, `ServicoDeTraducaoFake`). O plugin real não entra nos testes.
- Num cardápio parado, depois do primeiro segundo, nenhum frame chama o nativo.
- A tradução aparece cerca de 3 frames depois do texto (0,2 s a 0,6 s). É o custo de não piscar.
- Uma palavra solta de outro idioma, num frame com um idioma dominante, é traduzida como esse idioma.
- O texto traduzido usa uma fonte do tamanho que cabe na caixa (busca binária, com cache por caixa arredondada em 4 px). Um texto muito longo numa caixa pequena é cortado na borda.
- Congelado, a lente e o modo do preview ficam travados: a cópia do preview não acompanharia a troca.
- A Fase 5 traz a tela de modelos (apagar, espaço em disco). Esta fase só baixa sob demanda.

## Fontes

- ML Kit Language ID: https://developers.google.com/ml-kit/language/identification/android
- ML Kit Translation: https://developers.google.com/ml-kit/language/translation/android
- `PreviewView.getBitmap()`, na referência do `androidx.camera.view`.
