# ADR 0005 — Gestão dos modelos de tradução: regra de rede e espaço no Dart

- **Status:** aceito
- **Data:** 2026-11-30

## Contexto

Cada modelo de tradução do ML Kit tem cerca de 30 MB e fica no aparelho depois do download. Até a Fase 4, o app baixava os modelos do par só pelo aviso da tradução ao vivo, e nunca apagava um modelo. A Fase 5 cria uma tela para ver, baixar e apagar os modelos, com uma regra de Wi-Fi e de espaço em disco.

## Decisão

1. **O Kotlin informa os fatos; o Dart decide.**
   - O Kotlin entrega a rede ativa (`redeAtual`: Wi-Fi, dados móveis, outra ou nenhuma) e o espaço livre (`espacoLivreEmBytes`).
   - A `RegraDeModelos` (Dart puro, no `_core`) decide: `PodeBaixar`, `PrecisaDeWifi`, `SemRede` ou `SemEspaco`. Os testes cobrem cada caso sem aparelho.
   - A rede vem do `NetworkCapabilities` do `ConnectivityManager`. O `activeNetworkInfo.type` está obsoleto desde o Android 10. A leitura usa a permissão `ACCESS_NETWORK_STATE`, uma permissão "normal" que o Android concede na instalação.
   - O espaço vem do `StatFs(filesDir).availableBytes`. O `availableBytes`, e não o `freeBytes`, desconta o espaço que o Android reserva para o sistema.
2. **A regra decide antes de chamar o ML Kit.**
   - Com `requireWifi()` nos dados móveis, a `Task` do download do ML Kit não falha: ela fica pendente até aparecer um Wi-Fi. A tela mostraria "baixando" para sempre.
   - Por isso, a regra roda **antes**, com a rede e o espaço lidos na hora do toque, e não na abertura da tela. Sem Wi-Fi e sem a permissão dos dados móveis, o app nem chama o ML Kit e mostra o motivo.
3. **Espaço: o modelo e uma reserva.**
   - O ML Kit não informa o tamanho exato do modelo antes do download. A regra usa a estimativa de 30 MB da documentação.
   - O download só começa se sobrarem 200 MB depois dele. Com pouco espaço, o Android começa a falhar em outras gravações, e o download pode falhar no meio, depois de gastar os dados.
4. **Apagar.**
   - O inglês não pode ser apagado: o ML Kit usa o inglês como idioma "ponte" nas traduções entre 2 idiomas que não são o inglês. A tela não mostra o botão de apagar para ele.
   - Apagar o modelo do idioma de destino funciona, mas a tela avisa: a próxima tradução vai pedir o download de novo.
   - Antes de apagar, o Kotlin libera os `Translator` do cache que usam o idioma. Um tradutor aberto guarda o modelo carregado e apontaria para um modelo apagado.
5. **A lista.**
   - A tela mostra os idiomas do seletor de destino e também os modelos baixados fora dele. Sem isso, um modelo baixado por outra versão do app ocuparia espaço sem um jeito de apagar.
   - Os baixados vêm primeiro, porque são os que ocupam espaço.
   - O download baixa 1 idioma pelo `RemoteModelManager.download`, sem criar um `Translator`. O download da tradução ao vivo (Fase 3) continua a baixar o par pelo `Translator`.

## Alternativas descartadas

- **Deixar o ML Kit decidir com o `requireWifi()` sozinho.** É menos código, mas a `Task` pendente nos dados móveis não dá um retorno à tela.
- **Medir o tamanho de cada modelo depois do download** (pela pasta do ML Kit). A pasta é interna do ML Kit e pode mudar entre versões. A estimativa da documentação basta para a regra.
- **Um download em segundo plano com o `WorkManager`**, que continuaria com o app fechado. Os modelos têm 30 MB e baixam em segundos no Wi-Fi. O `WorkManager` traria um worker nativo e o estado entre processos sem um ganho real aqui.
- **Guardar a escolha "permitir dados móveis" entre as aberturas do app.** A escolha fica só na tela aberta. Um gasto de dados é uma decisão de cada momento, e a opção desligada é o padrão seguro.

## Consequências

- A tela de modelos e o aviso da tradução ao vivo têm cada um a própria opção de dados móveis. As 2 começam desligadas.
- A estimativa de 30 MB pode ficar desatualizada se o ML Kit mudar os modelos. Ela fica num só lugar (`RegraDeModelos.tamanhoEstimadoBytes`).
- A rede "outra" (Ethernet, VPN sem Wi-Fi) conta como liberada. O `requireWifi()` do ML Kit pode segurar o download nesse caso. Um aparelho com Ethernet é raro num celular.

## Referências

- ML Kit, Translation: developers.google.com/ml-kit/language/translation
- ML Kit, gerenciar os modelos: developers.google.com/ml-kit/language/translation/android (seção "Manage translation models")
- Android, `NetworkCapabilities`: developer.android.com/reference/android/net/NetworkCapabilities
- Android, `StatFs`: developer.android.com/reference/android/os/StatFs
