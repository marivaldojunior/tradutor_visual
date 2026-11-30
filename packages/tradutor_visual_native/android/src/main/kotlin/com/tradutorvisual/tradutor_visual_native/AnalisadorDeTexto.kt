package com.tradutorvisual.tradutor_visual_native

import androidx.camera.core.ExperimentalGetImage
import androidx.camera.core.ImageProxy
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.TextRecognizer
import com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions
import com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions
import com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import java.util.concurrent.ConcurrentHashMap

/**
 * Roda o OCR do ML Kit em cada frame e envia os blocos de texto com as
 * caixas. Na Fase 4, o Dart escolhe o reconhecedor: latino, chinês, japonês
 * ou coreano ([usarEscrita]). A regra da escolha fica no Dart
 * (`SeletorDeEscrita`); o Kotlin só troca o modelo e informa, em cada frame,
 * qual modelo leu o frame.
 *
 * Coordenadas: este analisador **não** faz conta nenhuma. Ele envia ao Dart
 * os fatos do frame:
 * - o tamanho bruto do buffer (`ImageProxy.width/height`, no referencial do
 *   sensor, que costuma ficar "deitado");
 * - a `rotationDegrees` do frame;
 * - a lente e a resolução do Preview (de [InfoDoVinculo]).
 *
 * As caixas, porém, já vêm "em pé": o ML Kit recebe a rotação e devolve as
 * caixas na imagem girada. Passar rotação 0 ao ML Kit para receber caixas
 * brutas não serve: o reconhecedor lê o texto deitado e erra muito mais.
 */
@androidx.annotation.OptIn(markerClass = [ExperimentalGetImage::class])
internal class AnalisadorDeTexto(
    private val emitir: (FrameDeTextoMsg) -> Unit,
) : AnalisadorDeCamera {

    @Volatile var pausado: Boolean = false

    /**
     * A escrita dos próximos frames. O Dart muda pelo [usarEscrita], na thread
     * da plataforma; a análise lê na thread do CameraX. Por isso `@Volatile`.
     */
    @Volatile private var escrita: EscritaMsg = EscritaMsg.LATINA

    /**
     * Um reconhecedor por escrita, criado na primeira vez que o Dart pede.
     *
     * Decisão: criar sob demanda e guardar. Criar um `TextRecognizer` carrega
     * o modelo, o que leva dezenas a centenas de milissegundos. Criar a cada
     * troca atrasaria a sondagem; criar os 4 na abertura gastaria memória com
     * modelos que a maioria das sessões não usa. O [fechar] libera todos.
     *
     * Os modelos CJK vão dentro do APK (`text-recognition-chinese` e os
     * outros), e não pelo Google Play services: funcionam sem rede na primeira
     * vez, mas o APK cresce alguns MB por escrita. Veja o ADR 0004.
     */
    private val reconhecedores = ConcurrentHashMap<EscritaMsg, TextRecognizer>()

    fun usarEscrita(nova: EscritaMsg) {
        escrita = nova
    }

    private fun reconhecedorDe(escrita: EscritaMsg): TextRecognizer =
        reconhecedores.getOrPut(escrita) {
            when (escrita) {
                EscritaMsg.LATINA -> TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
                EscritaMsg.CHINESA -> TextRecognition.getClient(
                    ChineseTextRecognizerOptions.Builder().build(),
                )
                EscritaMsg.JAPONESA -> TextRecognition.getClient(
                    JapaneseTextRecognizerOptions.Builder().build(),
                )
                EscritaMsg.COREANA -> TextRecognition.getClient(
                    KoreanTextRecognizerOptions.Builder().build(),
                )
            }
        }

    override fun analisar(imagem: ImageProxy, info: InfoDoVinculo) {
        val mediaImage = imagem.image
        if (pausado || mediaImage == null) {
            imagem.close()
            return
        }
        // Lidos aqui, na thread de análise: o ImageProxy fecha antes de o
        // Dart receber o frame.
        val rotacao = imagem.imageInfo.rotationDegrees
        val largura = imagem.width
        val altura = imagem.height
        val resolucaoPreview = info.resolucaoPreview
        // A escrita é lida uma vez por frame: se o Dart trocar no meio do
        // `process`, o frame sai com o modelo que de fato leu o texto.
        val escritaDoFrame = escrita

        reconhecedorDe(escritaDoFrame).process(InputImage.fromMediaImage(mediaImage, rotacao))
            .addOnSuccessListener { texto ->
                if (pausado) return@addOnSuccessListener
                val blocos = texto.textBlocks.mapNotNull { bloco ->
                    val caixa = bloco.boundingBox ?: return@mapNotNull null
                    BlocoDeTextoMsg(
                        texto = bloco.text,
                        retangulo = RetanguloMsg(
                            esquerda = caixa.left.toDouble(),
                            topo = caixa.top.toDouble(),
                            direita = caixa.right.toDouble(),
                            base = caixa.bottom.toDouble(),
                        ),
                    )
                }
                // Um frame sem blocos também vai para o Dart: ele limpa o
                // overlay quando o texto sai da frente da câmera.
                emitir(
                    FrameDeTextoMsg(
                        larguraBruta = largura.toLong(),
                        alturaBruta = altura.toLong(),
                        rotacaoGraus = rotacao.toLong(),
                        lenteFrontal = info.lenteFrontal,
                        larguraPreview = resolucaoPreview?.width?.toLong(),
                        alturaPreview = resolucaoPreview?.height?.toLong(),
                        blocos = blocos,
                        timestampMs = System.currentTimeMillis(),
                        escrita = escritaDoFrame,
                    ),
                )
            }
            // O ImageProxy só fecha depois do OCR: o InputImage usa o mesmo buffer.
            .addOnCompleteListener { imagem.close() }
    }

    fun fechar() {
        reconhecedores.values.forEach { it.close() }
        reconhecedores.clear()
    }
}
