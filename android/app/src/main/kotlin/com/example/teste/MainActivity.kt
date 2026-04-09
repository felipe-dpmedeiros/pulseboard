package com.example.teste

import android.os.Build
import android.util.Log
import com.google.ai.edge.litertlm.Backend
import com.google.ai.edge.litertlm.Content
import com.google.ai.edge.litertlm.Contents
import com.google.ai.edge.litertlm.Conversation
import com.google.ai.edge.litertlm.ConversationConfig
import com.google.ai.edge.litertlm.Engine
import com.google.ai.edge.litertlm.EngineConfig
import com.google.ai.edge.litertlm.LogSeverity
import com.google.ai.edge.litertlm.Message
import com.google.ai.edge.litertlm.OpenApiTool
import com.google.ai.edge.litertlm.ToolProvider
import com.google.ai.edge.litertlm.tool
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale
import org.json.JSONArray
import org.json.JSONObject

class MainActivity : FlutterActivity() {
	private val channelName = "pulseboard/local_ai"
	private val tag = "PulseboardLocalAI"

	private data class LocalRuntime(
		val modelId: String,
		val modelPath: String,
		val backendLabel: String,
		val engine: Engine,
		var conversation: Conversation,
		var toolSignature: String,
	)

	@Volatile
	private var runtime: LocalRuntime? = null

	override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
		super.configureFlutterEngine(flutterEngine)

		MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
			.setMethodCallHandler { call, result ->
				when (call.method) {
					"isAvailable" -> {
						result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.S)
					}

					"initializeModel" -> {
						handleInitializeModel(call, result)
					}

					"generate" -> {
						handleGenerate(call, result)
					}

					"disposeModel" -> {
						cleanupRuntime()
						result.success(true)
					}

					else -> result.notImplemented()
				}
			}
	}

	override fun onDestroy() {
		cleanupRuntime()
		super.onDestroy()
	}

	private fun handleInitializeModel(call: MethodCall, result: MethodChannel.Result) {
		if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
			result.error(
				"UNSUPPORTED_SDK",
				"IA local requer Android 12+ (API 31).",
				null,
			)
			return
		}

		val modelId = call.argument<String>("modelId") ?: "gemma-3n-e2b"
		val modelPathArg = call.argument<String>("modelPath")
		val backendLabel =
			(call.argument<String>("backend") ?: "gpu").lowercase(Locale.getDefault())
		val maxTokens = call.argument<Int>("maxTokens") ?: 1024

		val resolvedPath = resolveModelPath(modelId = modelId, requestedPath = modelPathArg)
		if (resolvedPath == null) {
			result.error(
				"MODEL_NOT_FOUND",
				"Nao encontrei o arquivo .litertlm. Informe um caminho valido para o modelo local.",
				null,
			)
			return
		}

		Thread {
			try {
				Engine.setNativeMinLogSeverity(LogSeverity.ERROR)

				val engine = Engine(
					EngineConfig(
						modelPath = resolvedPath,
						backend = createBackend(backendLabel),
						maxNumTokens = maxTokens,
						cacheDir = cacheDir.absolutePath,
					)
				)
				engine.initialize()

				val conversation =
					engine.createConversation(
						ConversationConfig(
							systemInstruction = Contents.of(defaultSystemPrompt()),
							automaticToolCalling = false,
						)
					)

				synchronized(this) {
					cleanupRuntimeLocked()
					runtime =
						LocalRuntime(
							modelId = modelId,
							modelPath = resolvedPath,
							backendLabel = backendLabel,
							engine = engine,
							conversation = conversation,
							toolSignature = "",
						)
				}

				runOnUiThread { result.success(true) }
			} catch (e: Exception) {
				Log.e(tag, "Falha ao inicializar modelo local", e)
				runOnUiThread {
					result.error(
						"INIT_FAILED",
						e.message ?: "Falha desconhecida ao inicializar o modelo local.",
						null,
					)
				}
			}
		}.start()
	}

	private fun handleGenerate(call: MethodCall, result: MethodChannel.Result) {
		val prompt = (call.argument<String>("prompt") ?: "").trim()
		if (prompt.isEmpty()) {
			result.error("EMPTY_PROMPT", "Prompt vazio.", null)
			return
		}

		val context = call.argument<Map<String, Any?>>("context") ?: emptyMap()
		val tools = call.argument<List<Map<String, Any?>>>("tools") ?: emptyList()

		if (runtime == null) {
			result.error(
				"MODEL_NOT_READY",
				"Modelo local nao foi inicializado. Carregue um .litertlm antes de conversar.",
				null,
			)
			return
		}

		Thread {
			try {
				ensureConversationTools(tools)

				val activeRuntime = synchronized(this) { runtime }
					?: throw IllegalStateException("Modelo local nao inicializado.")

				val finalPrompt = buildPrompt(prompt = prompt, context = context)
				val message =
					activeRuntime.conversation.sendMessage(Contents.of(Content.Text(finalPrompt)))
				val messageText = extractMessageText(message)

				val extractedToolCalls = extractToolCalls(message)
				val text =
					messageText.ifBlank {
						if (extractedToolCalls.isNotEmpty()) {
							"Solicitacao entendida. Identifiquei acoes que exigem confirmacao antes da execucao."
						} else {
							"Resposta local concluida."
						}
					}

				val payload =
					mapOf(
						"text" to text,
						"toolCalls" to extractedToolCalls,
						"model" to activeRuntime.modelId,
						"local" to true,
					)

				runOnUiThread { result.success(payload) }
			} catch (e: Exception) {
				Log.e(tag, "Falha na inferencia local", e)
				runOnUiThread {
					result.error(
						"GENERATION_FAILED",
						e.message ?: "Falha desconhecida durante a inferencia local.",
						null,
					)
				}
			}
		}.start()
	}

	private fun ensureConversationTools(tools: List<Map<String, Any?>>) {
		synchronized(this) {
			val active = runtime ?: throw IllegalStateException("Modelo local nao inicializado")
			val signature = buildToolSignature(tools)
			if (signature == active.toolSignature) {
				return
			}

			try {
				active.conversation.close()
			} catch (_: Exception) {
			}

			active.conversation =
				active.engine.createConversation(
					ConversationConfig(
						systemInstruction = Contents.of(defaultSystemPrompt()),
						tools = buildTools(tools),
						automaticToolCalling = false,
					)
				)
			active.toolSignature = signature
		}
	}

	private fun buildTools(toolSpecs: List<Map<String, Any?>>): List<ToolProvider> {
		return toolSpecs.mapNotNull { spec ->
			val name = (spec["name"] as? String)?.trim().orEmpty()
			if (name.isEmpty()) {
				return@mapNotNull null
			}
			val description = (spec["description"] as? String)?.trim().orEmpty()
			val parameters = (spec["parameters"] as? Map<*, *>) ?: emptyMap<String, Any?>()
			tool(DynamicOpenApiTool(name, description, parameters))
		}
	}

	private fun extractMessageText(message: Message): String {
		return message.contents.contents
			.mapNotNull { content -> (content as? Content.Text)?.text }
			.joinToString("\n")
			.trim()
	}

	private fun buildToolSignature(toolSpecs: List<Map<String, Any?>>): String {
		return toolSpecs
			.map { spec ->
				val name = (spec["name"] as? String)?.trim().orEmpty()
				val params = (spec["parameters"] as? Map<*, *>)?.toString().orEmpty()
				"$name|$params"
			}
			.sorted()
			.joinToString("||")
	}

	private fun buildPrompt(prompt: String, context: Map<String, Any?>): String {
		val contextJson = toJsonString(context)
		return """
			CONTEXTO_FINANCEIRO_JSON:
			$contextJson

			SOLICITACAO_DO_USUARIO:
			$prompt
		""".trimIndent()
	}

	private fun defaultSystemPrompt(): String {
		return """
			Voce e um assistente financeiro local focado em educacao financeira.
			- Nao faca recomendacao direta de compra ou venda de ativos.
			- Sempre priorize linguagem clara, objetiva e segura.
			- Quando precisar executar acao interna no app, use ferramentas (tool call) em vez de inventar execucao.
			- Responda em portugues do Brasil.
		""".trimIndent()
	}

	private fun extractToolCalls(message: Message): List<Map<String, Any>> {
		return message.toolCalls.map { call ->
			val arguments = parseArguments(call.arguments)
			mapOf(
				"name" to call.name,
				"arguments" to arguments,
			)
		}
	}

	private fun parseArguments(raw: Any?): Map<String, Any> {
		if (raw == null) {
			return emptyMap()
		}

		return when (raw) {
			is Map<*, *> -> raw.entries.associate { (key, value) ->
				key.toString() to sanitizeJsonValue(value)
			}
			is String -> parseJsonMap(raw)
			else -> parseJsonMap(raw.toString())
		}
	}

	private fun parseJsonMap(raw: String): Map<String, Any> {
		return try {
			val obj = JSONObject(raw)
			jsonObjectToMap(obj)
		} catch (_: Exception) {
			mapOf("value" to raw)
		}
	}

	private fun toJsonString(context: Map<String, Any?>): String {
		return try {
			anyToJsonValue(context).toString()
		} catch (_: Exception) {
			"{}"
		}
	}

	private fun anyToJsonValue(value: Any?): Any {
		return when (value) {
			null -> JSONObject.NULL
			is Map<*, *> -> {
				val obj = JSONObject()
				for ((k, v) in value) {
					obj.put(k.toString(), anyToJsonValue(v))
				}
				obj
			}
			is Iterable<*> -> {
				val arr = JSONArray()
				for (item in value) {
					arr.put(anyToJsonValue(item))
				}
				arr
			}
			is Number,
			is Boolean,
			is String -> value
			else -> value.toString()
		}
	}

	private fun jsonObjectToMap(obj: JSONObject): Map<String, Any> {
		val out = mutableMapOf<String, Any>()
		for (key in obj.keys()) {
			val value = obj.get(key)
			out[key] = sanitizeJsonValue(value)
		}
		return out
	}

	private fun jsonArrayToList(arr: JSONArray): List<Any> {
		val out = mutableListOf<Any>()
		for (i in 0 until arr.length()) {
			out.add(sanitizeJsonValue(arr.get(i)))
		}
		return out
	}

	private fun sanitizeJsonValue(value: Any?): Any {
		return when (value) {
			null,
			JSONObject.NULL -> ""
			is JSONObject -> jsonObjectToMap(value)
			is JSONArray -> jsonArrayToList(value)
			is Number,
			is Boolean,
			is String -> value
			else -> value.toString()
		}
	}

	private fun resolveModelPath(modelId: String, requestedPath: String?): String? {
		if (!requestedPath.isNullOrBlank()) {
			val file = File(requestedPath)
			if (file.exists() && file.isFile) {
				return file.absolutePath
			}
		}

		val extDir = getExternalFilesDir(null) ?: return null
		val candidatePaths = listOf(
			File(extDir, "models/$modelId.litertlm"),
			File(extDir, "models/${modelId.replace('-', '_')}.litertlm"),
			File(extDir, "$modelId.litertlm"),
		)

		return candidatePaths.firstOrNull { it.exists() && it.isFile }?.absolutePath
	}

	private fun createBackend(backendLabel: String): Backend {
		return when (backendLabel.lowercase(Locale.getDefault())) {
			"cpu" -> Backend.CPU()
			"npu" -> Backend.NPU(nativeLibraryDir = applicationInfo.nativeLibraryDir)
			else -> Backend.GPU()
		}
	}

	private fun cleanupRuntime() {
		synchronized(this) {
			cleanupRuntimeLocked()
		}
	}

	private fun cleanupRuntimeLocked() {
		val active = runtime ?: return
		try {
			active.conversation.close()
		} catch (_: Exception) {
		}
		try {
			active.engine.close()
		} catch (_: Exception) {
		}
		runtime = null
	}

	private class DynamicOpenApiTool(
		private val name: String,
		private val description: String,
		private val parameters: Map<*, *>,
	) : OpenApiTool {
		override fun getToolDescriptionJsonString(): String {
			val properties = JSONObject()
			val required = JSONArray()

			for ((rawKey, rawType) in parameters) {
				val key = rawKey.toString().trim()
				if (key.isEmpty()) {
					continue
				}

				val type = normalizeType(rawType?.toString().orEmpty())
				val prop =
					JSONObject()
						.put("type", type)
						.put("description", "Parametro $key")
				properties.put(key, prop)
				required.put(key)
			}

			val schema =
				JSONObject()
					.put("name", name)
					.put("description", description)
					.put(
						"parameters",
						JSONObject()
							.put("type", "object")
							.put("properties", properties)
							.put("required", required),
					)

			return schema.toString()
		}

		override fun execute(paramsJsonString: String): String {
			return "{\"status\":\"awaiting_confirmation\"}"
		}

		private fun normalizeType(raw: String): String {
			val normalized = raw.lowercase(Locale.getDefault())
			return when {
				normalized.contains("number") || normalized.contains("float") || normalized.contains("double") -> "number"
				normalized.contains("int") -> "integer"
				normalized.contains("bool") -> "boolean"
				else -> "string"
			}
		}
	}
}
