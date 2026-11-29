package com.tradutorvisual.tradutor_visual_native

import androidx.camera.core.ExperimentalGetImage
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions

/**
 * Roda o OCR latino do ML Kit em cada frame e envia os blocos de texto com as
 * caixas. A Fase 4 adiciona os reconhecedores CJK (chinês, japonês, coreano).
 *
 * Detalhe de coordenadas: o sensor da câmera costuma ficar "deitado" (a
 * imagem chega com `rotationDegrees` = 90 no celular em pé). O ML Kit recebe
 * essa rotação e devolve as caixas já na orientação "em pé". Por isso a
 * largura e a altura enviadas ao Dart também são as da imagem em pé: elas
 * trocam de lugar quando a rotação é 90 ou 270.
 */
@androidx.annotation.OptIn(markerClass = [ExperimentalGetImage::class])
internal class AnalisadorDeTexto(
    private val emitir: (FrameDeTextoMsg) -> Unit,
) : ImageAnalysis.Analyzer {

    @Volatile var pausado: Boolean = false

    private val reconhecedor = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)

    override fun analyze(imageProxy: ImageProxy) {
        val mediaImage = imageProxy.image
        if (pausado || mediaImage == null) {
            imageProxy.close()
            return
        }
        val rotacao = imageProxy.imageInfo.rotationDegrees
        val emPe = rotacao == 90 || rotacao == 270
        val largura = if (emPe) imageProxy.height else imageProxy.width
        val altura = if (emPe) imageProxy.width else imageProxy.height

        reconhecedor.process(InputImage.fromMediaImage(mediaImage, rotacao))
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
                        larguraImagem = largura.toLong(),
                        alturaImagem = altura.toLong(),
                        blocos = blocos,
                        timestampMs = System.currentTimeMillis(),
                    ),
                )
            }
            // O ImageProxy só fecha depois do OCR: o InputImage usa o mesmo buffer.
            .addOnCompleteListener { imageProxy.close() }
    }

    fun fechar() = reconhecedor.close()
}
