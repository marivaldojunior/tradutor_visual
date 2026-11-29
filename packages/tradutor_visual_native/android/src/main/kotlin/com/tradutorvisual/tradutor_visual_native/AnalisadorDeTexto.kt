package com.tradutorvisual.tradutor_visual_native

import androidx.camera.core.ExperimentalGetImage
import androidx.camera.core.ImageProxy
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions

/**
 * Roda o OCR latino do ML Kit em cada frame e envia os blocos de texto com as
 * caixas. A Fase 4 adiciona os reconhecedores CJK (chinês, japonês, coreano).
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

    private val reconhecedor = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)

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
                        larguraBruta = largura.toLong(),
                        alturaBruta = altura.toLong(),
                        rotacaoGraus = rotacao.toLong(),
                        lenteFrontal = info.lenteFrontal,
                        larguraPreview = resolucaoPreview?.width?.toLong(),
                        alturaPreview = resolucaoPreview?.height?.toLong(),
                        blocos = blocos,
                        timestampMs = System.currentTimeMillis(),
                    ),
                )
            }
            // O ImageProxy só fecha depois do OCR: o InputImage usa o mesmo buffer.
            .addOnCompleteListener { imagem.close() }
    }

    fun fechar() = reconhecedor.close()
}
