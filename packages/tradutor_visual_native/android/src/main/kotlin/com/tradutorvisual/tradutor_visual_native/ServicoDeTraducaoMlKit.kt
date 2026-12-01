package com.tradutorvisual.tradutor_visual_native

import com.google.android.gms.tasks.Task
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.common.model.DownloadConditions
import com.google.mlkit.common.model.RemoteModelManager
import com.google.mlkit.nl.languageid.LanguageIdentification
import com.google.mlkit.nl.languageid.LanguageIdentificationOptions
import com.google.mlkit.nl.translate.TranslateLanguage
import com.google.mlkit.nl.translate.TranslateRemoteModel
import com.google.mlkit.nl.translate.Translation
import com.google.mlkit.nl.translate.Translator
import com.google.mlkit.nl.translate.TranslatorOptions

/**
 * Language ID e tradução do ML Kit, tudo no aparelho (Fase 3).
 *
 * Regra do ADR 0001: esta classe só entrega dados crus. Ela não escolhe o
 * idioma de origem, não aplica limite de confiança e não decide quando
 * baixar um modelo. O Dart decide tudo isso (veja o `docs/adr/0003`).
 *
 * Armadilhas do ML Kit Translation (fonte:
 * https://developers.google.com/ml-kit/language/translation/android):
 * - Cada idioma tem um modelo de cerca de 30 MB, baixado sob demanda. O app
 *   não traz os modelos no APK.
 * - Os modelos traduzem de e para o inglês. Um par sem inglês (por exemplo,
 *   espanhol → português) passa pelo inglês, e a qualidade cai um pouco.
 * - O `Translator` segura memória nativa (o modelo carregado). Chame
 *   `close()` quando ele não serve mais.
 */
internal class ServicoDeTraducaoMlKit : TraducaoHostApi {

    /**
     * Limite mínimo do Language ID, e não o padrão de 0,5 do
     * `identifyLanguage`. Assim o ML Kit devolve todos os candidatos com a
     * confiança, e o Dart aplica o limite dele (ADR 0001: o Kotlin entrega
     * dados crus). 0,01 é o padrão do `identifyPossibleLanguages`.
     *
     * Fonte: https://developers.google.com/ml-kit/language/identification/android
     */
    private val identificador = LanguageIdentification.getClient(
        LanguageIdentificationOptions.Builder().setConfidenceThreshold(LIMITE_MINIMO).build(),
    )

    private val gerenciador = RemoteModelManager.getInstance()

    /**
     * Cache de `Translator` por par (origem, destino), em ordem de uso (LRU).
     *
     * Por que um cache: criar um `Translator` e carregar o modelo custa
     * dezenas de ms. Num cardápio, o mesmo par traduz dezenas de blocos.
     *
     * Por que um limite: cada `Translator` aberto segura o modelo na memória
     * nativa. Um texto em 5 idiomas abriria 5 tradutores sem limite. O par
     * menos usado sai do cache e recebe `close()`.
     *
     * Armadilha do `close()`: um par pode sair do cache com uma tradução em
     * andamento. Fechar nesse momento faz a tradução falhar. Por isso cada
     * entrada conta as chamadas em andamento, e o `close()` espera a última
     * terminar.
     *
     * Alternativa descartada: `lifecycle.addObserver(translator)`, como a
     * documentação sugere para Activity e Fragment. O plugin não é dono de
     * um `Lifecycle` próprio, e o tradutor precisa viver entre as telas.
     * Aqui o fim é o [fechar], chamado no `onDetachedFromEngine`.
     */
    private val tradutores = object : LinkedHashMap<Par, EntradaDeTradutor>(8, 0.75f, true) {
        override fun removeEldestEntry(maisAntigo: MutableMap.MutableEntry<Par, EntradaDeTradutor>): Boolean {
            if (size <= MAX_TRADUTORES) return false
            maisAntigo.value.liberar()
            return true
        }
    }

    override fun identificarIdiomas(
        texto: String,
        callback: (Result<List<IdiomaIdentificadoMsg>>) -> Unit,
    ) {
        identificador.identifyPossibleLanguages(texto).responder(callback, "idioma") { idiomas ->
            idiomas.map { IdiomaIdentificadoMsg(it.languageTag, it.confidence.toDouble()) }
        }
    }

    override fun idiomasDeTraducao(): List<String> = TranslateLanguage.getAllLanguages()

    override fun modeloBaixado(idioma: String, callback: (Result<Boolean>) -> Unit) {
        val codigo = TranslateLanguage.fromLanguageTag(idioma)
            ?: return callback(Result.success(false))
        gerenciador.isModelDownloaded(TranslateRemoteModel.Builder(codigo).build())
            .responder(callback, "modelo") { it }
    }

    /**
     * Baixa os modelos que faltam no par. O ML Kit não informa o progresso
     * do download: a `Task` só termina. Por isso a UI mostra um progresso
     * indeterminado.
     *
     * Armadilha do `requireWifi()`: sem Wi-Fi, a `Task` pode ficar pendente
     * até a rede certa aparecer, em vez de falhar. A UI deixa o usuário
     * liberar os dados móveis.
     */
    override fun baixarModelos(
        origem: String,
        destino: String,
        permitirDadosMoveis: Boolean,
        callback: (Result<Unit>) -> Unit,
    ) {
        val condicoes = DownloadConditions.Builder()
            .apply { if (!permitirDadosMoveis) requireWifi() }
            .build()
        usarTradutor(origem, destino, callback) { tradutor ->
            // onSuccessTask repassa a falha original, com a mensagem do ML Kit.
            tradutor.downloadModelIfNeeded(condicoes).onSuccessTask { Tasks.forResult(Unit) }
        }
    }

    /**
     * Traduz sem baixar nada. O Dart confere os modelos antes e pede o
     * download ao usuário. Chamar `downloadModelIfNeeded()` aqui baixaria
     * 30 MB em silêncio, talvez nos dados móveis.
     */
    override fun traduzir(
        texto: String,
        origem: String,
        destino: String,
        callback: (Result<String>) -> Unit,
    ) {
        usarTradutor(origem, destino, callback) { tradutor -> tradutor.translate(texto) }
    }

    /** Fecha o Language ID e todos os tradutores. Chame uma vez, no fim. */
    override fun modelosBaixados(callback: (Result<List<String>>) -> Unit) {
        gerenciador.getDownloadedModels(TranslateRemoteModel::class.java)
            .responder(callback, "modelos") { modelos -> modelos.map { it.language } }
    }

    /**
     * Fase 5: baixa o modelo de 1 idioma pelo `RemoteModelManager`, sem criar
     * um `Translator`. O [baixarModelos] da Fase 3 baixa um par pelo
     * `Translator`, porque a tradução ao vivo já tem o par; a tela de
     * modelos trata 1 idioma de cada vez.
     */
    override fun baixarModelo(
        idioma: String,
        permitirDadosMoveis: Boolean,
        callback: (Result<Unit>) -> Unit,
    ) {
        val modelo = modeloDe(idioma) ?: return callback(naoSuportado(idioma))
        val condicoes = DownloadConditions.Builder()
            .apply { if (!permitirDadosMoveis) requireWifi() }
            .build()
        gerenciador.download(modelo, condicoes).responder(callback, "download") { }
    }

    /**
     * Fase 5: apaga o modelo de 1 idioma.
     *
     * Armadilha: um `Translator` aberto guarda o modelo carregado. Antes de
     * apagar, o serviço libera os tradutores do cache que usam o idioma. Um
     * tradutor com uma chamada em andamento fecha quando a chamada termina
     * ([EntradaDeTradutor.liberar]). Sem isso, a próxima tradução usaria um
     * tradutor que aponta para um modelo apagado.
     */
    override fun apagarModelo(idioma: String, callback: (Result<Unit>) -> Unit) {
        val modelo = modeloDe(idioma) ?: return callback(naoSuportado(idioma))
        val codigo = modelo.language
        val usam = tradutores.keys.filter { it.origem == codigo || it.destino == codigo }
        usam.forEach { par -> tradutores.remove(par)?.liberar() }
        gerenciador.deleteDownloadedModel(modelo).responder(callback, "apagar") { }
    }

    private fun modeloDe(idioma: String): TranslateRemoteModel? =
        TranslateLanguage.fromLanguageTag(idioma)?.let { TranslateRemoteModel.Builder(it).build() }

    private fun <T> naoSuportado(idioma: String): Result<T> = Result.failure(
        FlutterError("idioma-nao-suportado", "Idioma não suportado: $idioma"),
    )

    fun fechar() {
        identificador.close()
        tradutores.values.forEach { it.liberar() }
        tradutores.clear()
    }

    /**
     * Pega o tradutor do par no cache, conta a chamada em andamento e
     * responde ao Dart no fim. Os listeners das `Task` rodam na main thread,
     * a mesma do cache, então o mapa não precisa de lock.
     */
    private fun <T> usarTradutor(
        origem: String,
        destino: String,
        callback: (Result<T>) -> Unit,
        acao: (Translator) -> Task<T>,
    ) {
        val par = Par.de(origem, destino) ?: return callback(
            Result.failure(
                FlutterError("idioma-nao-suportado", "Par não suportado: $origem → $destino"),
            ),
        )
        val entrada = tradutores.getOrPut(par) { EntradaDeTradutor(par.criarTradutor()) }
        entrada.emAndamento++
        acao(entrada.tradutor)
            .addOnCompleteListener { entrada.terminar() }
            .responder(callback, "traducao") { it }
    }

    private fun <T, R> Task<T>.responder(
        callback: (Result<R>) -> Unit,
        codigo: String,
        converter: (T) -> R,
    ) {
        addOnSuccessListener { callback(Result.success(converter(it))) }
        addOnFailureListener { erro ->
            callback(Result.failure(FlutterError(codigo, erro.message ?: erro.toString())))
        }
    }

    /** Par de idiomas já convertido para as constantes do `TranslateLanguage`. */
    private data class Par(val origem: String, val destino: String) {
        fun criarTradutor(): Translator = Translation.getClient(
            TranslatorOptions.Builder()
                .setSourceLanguage(origem)
                .setTargetLanguage(destino)
                .build(),
        )

        companion object {
            fun de(origem: String, destino: String): Par? {
                val o = TranslateLanguage.fromLanguageTag(origem) ?: return null
                val d = TranslateLanguage.fromLanguageTag(destino) ?: return null
                return Par(o, d)
            }
        }
    }

    /** Um `Translator` e o número de chamadas que ainda usam ele. */
    private class EntradaDeTradutor(val tradutor: Translator) {
        var emAndamento = 0
        private var fecharNoFim = false

        fun terminar() {
            emAndamento--
            if (fecharNoFim && emAndamento == 0) tradutor.close()
        }

        /** Fecha agora ou, com uma chamada em andamento, quando ela terminar. */
        fun liberar() {
            if (emAndamento == 0) tradutor.close() else fecharNoFim = true
        }
    }

    private companion object {
        const val LIMITE_MINIMO = 0.01f

        /**
         * 3 pares cobrem o uso normal: um destino e 1 a 3 idiomas de origem
         * na mesma cena. Cada par a mais segura outro modelo na memória.
         */
        const val MAX_TRADUTORES = 3
    }
}
