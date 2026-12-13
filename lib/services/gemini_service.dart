import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Modelos gratuitos elegidos (spec §7.1). Cambiar el modelo = tocar solo aquí.
const String kGeminiPrimaryModel = 'gemini-3.8-flash';
const String kGeminiFallbackModel = 'gemini-3.5-flash-lite';

class GeminiException implements Exception {
  GeminiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class ExtractedCapture {
  ExtractedCapture({
    this.amount,
    this.dateIso,
    this.commerce,
    this.categorySuggestion,
    this.kind,
    this.confidence,
  });

  final double? amount;
  final String? dateIso;
  final String? commerce;
  final String? categorySuggestion;
  final String? kind; // gasto | ingreso
  final double? confidence;
}

class GeminiService {
  GeminiService(this._httpClient);
  final http.Client _httpClient;

  Uri _endpoint(String model) => Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
      );

  Future<String> _generateText({
    required String apiKey,
    required List<Map<String, dynamic>> parts,
    bool expectJson = false,
    List<String> models = const [kGeminiPrimaryModel, kGeminiFallbackModel],
    Duration timeout = const Duration(seconds: 60),
    int? maxOutputTokens,
  }) async {
    Object? lastError;
    for (final model in models) {
      try {
        final resp = await _httpClient
            .post(
              _endpoint(model),
              headers: {
                'Content-Type': 'application/json',
                'x-goog-api-key': apiKey,
              },
              body: jsonEncode({
                'contents': [
                  {
                    'parts': parts,
                  },
                ],
                'generationConfig': {
                  'temperature': 0.1,
                  if (maxOutputTokens != null)
                    'maxOutputTokens': maxOutputTokens,
                  if (expectJson) 'responseMimeType': 'application/json',
                },
              }),
            )
            .timeout(timeout);
        if (resp.statusCode == 200) {
          final decoded = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
          final candidates = decoded['candidates'] as List?;
          if (candidates == null || candidates.isEmpty) {
            throw GeminiException('Gemini no devolvió respuesta.');
          }
          final content = candidates.first['content'] as Map<String, dynamic>?;
          final partsResp = (content?['parts'] as List?) ?? const [];
          final text = partsResp
              .map((p) => (p as Map)['text']?.toString() ?? '')
              .join();
          if (text.trim().isEmpty) {
            throw GeminiException('Gemini devolvió texto vacío.');
          }
          return text;
        }
        // Reintentar con el modelo de respaldo ante cuota/errores del servidor.
        if (resp.statusCode == 429 || resp.statusCode == 404 || resp.statusCode >= 500) {
          lastError = GeminiException(
            'Error ${resp.statusCode} de Gemini (${resp.statusCode == 429 ? 'cuota gratuita agotada' : 'modelo/servidor no disponible'}).',
          );
          continue;
        }
        if (resp.statusCode == 400 || resp.statusCode == 403) {
          throw GeminiException(
            'Gemini rechazó la solicitud (${resp.statusCode}). Revisa tu API key.',
          );
        }
        throw GeminiException('Error ${resp.statusCode} de Gemini.');
      } on GeminiException {
        rethrow;
      } catch (e) {
        lastError = e;
      }
    }
    throw GeminiException(
      'No se pudo contactar a Gemini. ${lastError ?? ''}'.trim(),
    );
  }

  Future<bool> testConnection(String apiKey) async {
    final text = await _generateText(
      apiKey: apiKey,
      models: const [kGeminiFallbackModel, kGeminiPrimaryModel],
      timeout: const Duration(seconds: 20),
      maxOutputTokens: 16,
      parts: [
        {'text': 'Responde únicamente: OK'},
      ],
    );
    return text.trim().toUpperCase().contains('OK');
  }

  Future<ExtractedCapture> extractFromImage({
    required String apiKey,
    required File imageFile,
    required List<String> expenseCategories,
    required List<String> incomeCategories,
  }) async {
    final bytes = await imageFile.readAsBytes();
    final prompt = '''
Eres un extractor de datos financieros. De la imagen adjunta (comprobante, captura bancaria, Yape, Plin, tarjeta, etc.) devuelve únicamente JSON válido con esta estructura; si un dato no aparece, usa null:
{"monto": numero, "fecha": "AAAA-MM-DD", "comercio": "texto", "categoria_sugerida": "texto", "tipo": "gasto|ingreso", "confianza": 0.0}
Categorías de gasto disponibles: ${expenseCategories.join(', ')}.
Categorías de ingreso disponibles: ${incomeCategories.join(', ')}.
Reglas: la categoría_sugerida debe ser una de las listas según el tipo; si ninguna encaja usa "Otros" u "Otros ingresos". La fecha se interpreta como día/mes/año. No inventes montos: si no se lee un monto claro, usa null.''';
    final mime = imageFile.path.toLowerCase().endsWith('.png')
        ? 'image/png'
        : 'image/jpeg';
    final text = await _generateText(
      apiKey: apiKey,
      expectJson: true,
      maxOutputTokens: 350,
      parts: [
        {'text': prompt},
        {
          'inline_data': {
            'mime_type': mime,
            'data': base64Encode(bytes),
          }
        },
      ],
    );
    final cleaned = text
        .replaceAll('```json', '')
        .replaceAll('```', '')
        .trim();
    final Map<String, dynamic> json;
    try {
      json = jsonDecode(cleaned) as Map<String, dynamic>;
    } catch (_) {
      throw GeminiException('Gemini no devolvió JSON válido. Intenta con una captura más nítida.');
    }
    double? asDouble(Object? v) {
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v.replaceAll(',', '.'));
      return null;
    }

    return ExtractedCapture(
      amount: asDouble(json['monto']),
      dateIso: json['fecha']?.toString(),
      commerce: json['comercio']?.toString(),
      categorySuggestion: json['categoria_sugerida']?.toString(),
      kind: json['tipo']?.toString(),
      confidence: asDouble(json['confianza']),
    );
  }

  Future<String> summarize({
    required String apiKey,
    required Map<String, dynamic> aggregates,
  }) async {
    final prompt = '''
Eres un analista financiero personal. Con estos datos agregados y verificados (moneda: soles PEN) escribe un resumen breve en español, en Markdown, con exactamente estas secciones con encabezados ## :
## Resumen del periodo
## Dónde se concentra el gasto
## Comparativa con el periodo anterior
## Presupuestos en riesgo
## Patrones detectados
## 3 acciones concretas
Reglas estrictas: usa solo las cifras entregadas, no inventes montos ni comercios. Sé directo: máximo 450 palabras, frases cortas y viñetas donde ayuden. Sin consejos genéricos fuera de las 3 acciones.
Datos: ${jsonEncode(aggregates)}''';
    // Análisis = resumir totales ya calculados: basta el modelo Lite,
    // mucho más rápido y con menos tráfico que el Flash principal.
    // El Flash queda como respaldo ante errores/cuota del Lite.
    return _generateText(
      apiKey: apiKey,
      models: const [kGeminiFallbackModel, kGeminiPrimaryModel],
      timeout: const Duration(seconds: 35),
      maxOutputTokens: 1200,
      parts: [
        {'text': prompt},
      ],
    );
  }
}
