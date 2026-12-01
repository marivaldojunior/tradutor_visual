package com.tradutorvisual.tradutor_visual_native

import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.StatFs
import android.graphics.Bitmap
import android.os.Handler
import android.os.Looper
import androidx.camera.view.PreviewView
import androidx.lifecycle.LifecycleOwner
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import java.io.ByteArrayOutputStream
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * Ponto de entrada do plugin. Liga as 4 partes da ponte:
 *
 * - [PlataformaHostApi] (Pigeon): métodos que o Dart chama.
 * - [TraducaoHostApi] (Pigeon): Language ID e tradução ([ServicoDeTraducaoMlKit]).
 * - [FramesStreamHandler] (Pigeon, EventChannel): resultado do OCR de cada frame.
 * - [CameraPreviewFactory] (PlatformView): o preview da câmera.
 */
class TradutorVisualNativePlugin : FlutterPlugin, ActivityAware, PlataformaHostApi {

    private lateinit var contexto: Context
    private lateinit var analisador: AnalisadorDeTexto
    private lateinit var camera: CameraController
    private lateinit var fabricaDePreview: CameraPreviewFactory
    private lateinit var traducao: ServicoDeTraducaoMlKit
    private lateinit var executorDeCaptura: ExecutorService
    private val main = Handler(Looper.getMainLooper())
    private val emissor = EmissorDeFrames()
    private val permissao = PermissaoCameraHandler()
    private var activityBinding: ActivityPluginBinding? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        contexto = binding.applicationContext
        analisador = AnalisadorDeTexto(emissor::emitir)
        camera = CameraController(contexto, analisador, emissor::erro)
        fabricaDePreview = CameraPreviewFactory(camera)
        traducao = ServicoDeTraducaoMlKit()
        executorDeCaptura = Executors.newSingleThreadExecutor()
        PlataformaHostApi.setUp(binding.binaryMessenger, this)
        TraducaoHostApi.setUp(binding.binaryMessenger, traducao)
        FramesStreamHandler.register(binding.binaryMessenger, emissor)
        binding.platformViewRegistry.registerViewFactory(
            CameraPreviewFactory.VIEW_TYPE,
            fabricaDePreview,
        )
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        PlataformaHostApi.setUp(binding.binaryMessenger, null)
        TraducaoHostApi.setUp(binding.binaryMessenger, null)
        camera.liberar()
        analisador.fechar()
        // O Language ID e os Translator seguram modelos na memória nativa.
        traducao.fechar()
        executorDeCaptura.shutdown()
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activityBinding = binding
        permissao.activity = binding.activity
        binding.addRequestPermissionsResultListener(permissao)
        camera.lifecycleOwner = binding.activity as? LifecycleOwner
    }

    override fun onDetachedFromActivity() {
        activityBinding?.removeRequestPermissionsResultListener(permissao)
        activityBinding = null
        permissao.activity = null
        camera.lifecycleOwner = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()

    override fun statusPermissaoCamera(): StatusPermissaoMsg = permissao.status(contexto)

    override fun solicitarPermissaoCamera(callback: (Result<StatusPermissaoMsg>) -> Unit) =
        permissao.solicitar(callback)

    override fun pausarAnalise() {
        analisador.pausado = true
    }

    override fun retomarAnalise() {
        analisador.pausado = false
    }

    override fun usarLenteFrontal(frontal: Boolean) = camera.usarLenteFrontal(frontal)

    override fun usarModoDeEscala(modo: ModoDeEscalaMsg) {
        fabricaDePreview.scaleType = when (modo) {
            ModoDeEscalaMsg.PREENCHER_CENTRO -> PreviewView.ScaleType.FILL_CENTER
            ModoDeEscalaMsg.AJUSTAR_CENTRO -> PreviewView.ScaleType.FIT_CENTER
        }
    }

    override fun usarEscrita(escrita: EscritaMsg) = analisador.usarEscrita(escrita)

    /**
     * Fase 5: o transporte da rede ativa. O Kotlin só informa o fato; a regra
     * de baixar (Wi-Fi, dados móveis, espaço) fica no Dart (`RegraDeModelos`).
     *
     * Usa `NetworkCapabilities`, e não o `activeNetworkInfo.type`, que está
     * obsoleto desde o Android 10 (API 29). Sem rede ativa, as capacidades
     * vêm nulas.
     */
    override fun redeAtual(): TipoDeRedeMsg {
        val conectividade = contexto.getSystemService(ConnectivityManager::class.java)
        val capacidades = conectividade?.getNetworkCapabilities(conectividade.activeNetwork)
            ?: return TipoDeRedeMsg.NENHUMA
        return when {
            capacidades.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> TipoDeRedeMsg.WIFI
            capacidades.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) ->
                TipoDeRedeMsg.DADOS_MOVEIS
            else -> TipoDeRedeMsg.OUTRA
        }
    }

    /**
     * Fase 5: os bytes livres na partição dos dados do app, onde o ML Kit
     * guarda os modelos. `availableBytes` (e não `freeBytes`) desconta o
     * espaço que o Android reserva para o sistema.
     */
    override fun espacoLivreEmBytes(): Long = StatFs(contexto.filesDir.path).availableBytes

    /**
     * O `getBitmap()` roda na main thread (ele lê a TextureView). O JPEG
     * roda em outra thread: comprimir uma imagem do tamanho da tela leva
     * dezenas de ms e travaria a UI.
     */
    override fun capturarPreview(callback: (Result<ByteArray?>) -> Unit) {
        val imagem = fabricaDePreview.capturar() ?: return callback(Result.success(null))
        executorDeCaptura.execute {
            val bytes = ByteArrayOutputStream().use { saida ->
                imagem.compress(Bitmap.CompressFormat.JPEG, QUALIDADE_JPEG, saida)
                saida.toByteArray()
            }
            imagem.recycle()
            main.post { callback(Result.success(bytes)) }
        }
    }

    private companion object {
        /** 85 é nítido para ler o texto e fica abaixo de 1 MB na tela cheia. */
        const val QUALIDADE_JPEG = 85
    }
}

/** Guarda o sink do EventChannel enquanto o Dart escuta os frames. */
internal class EmissorDeFrames : FramesStreamHandler() {
    private var sink: PigeonEventSink<FrameDeTextoMsg>? = null

    override fun onListen(p0: Any?, sink: PigeonEventSink<FrameDeTextoMsg>) {
        this.sink = sink
    }

    override fun onCancel(p0: Any?) {
        sink = null
    }

    /** Os listeners do ML Kit rodam na main thread, a mesma do EventChannel. */
    fun emitir(frame: FrameDeTextoMsg) {
        sink?.success(frame)
    }

    fun erro(codigo: String, mensagem: String?) {
        sink?.error(codigo, mensagem, null)
    }
}
