import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import '../models/rules_model.dart';

class VerificationReport {
  final bool isPass;
  final double confidenceScore;
  final String documentType;
  final List<ViolatedClause> violatedClauses;
  final String rawApiResponse;
  final int processingTimeMs;
  final String aiModel;

  VerificationReport({
    required this.isPass, 
    required this.violatedClauses,
    this.confidenceScore = 1.0,
    this.documentType = 'Unknown',
    this.rawApiResponse = '',
    this.processingTimeMs = 0,
    this.aiModel = '',
  });

  factory VerificationReport.fromJson(Map<String, dynamic> json, {String rawResponse = '', int time = 0, String model = ''}) {
    var clausesJson = json['violatedClauses'] as List? ?? [];
    List<ViolatedClause> clauses =
        clausesJson.map((c) => ViolatedClause.fromJson(c)).toList();
    return VerificationReport(
      isPass: json['isPass'] ?? false,
      confidenceScore: (json['confidenceScore'] ?? 1.0).toDouble(),
      documentType: json['documentType'] ?? 'Unknown',
      violatedClauses: clauses,
      rawApiResponse: rawResponse,
      processingTimeMs: time,
      aiModel: model,
    );
  }
}

class ViolatedClause {
  final String title;
  final String subtitle;

  ViolatedClause({required this.title, required this.subtitle});

  factory ViolatedClause.fromJson(Map<String, dynamic> json) {
    return ViolatedClause(
      title: json['title'] ?? 'Unknown Clause',
      subtitle: json['subtitle'] ?? 'No details provided.',
    );
  }

  Map<String, dynamic> toJson() => {
    'title': title,
    'subtitle': subtitle,
  };
}

class VerificationEngine {
  static const String _apiKey = String.fromEnvironment(
    'GROQ_API_KEY', 
    defaultValue: ''
  );
  static const String _model = 'meta-llama/llama-4-scout-17b-16e-instruct';
  static const String _baseUrl = 'https://api.groq.com/openai/v1/chat/completions';

  Uint8List _optimizeImage(Uint8List bytes) {
    img.Image? image = img.decodeImage(bytes);
    if (image == null) return bytes;

    if (image.width > 1024 || image.height > 1024) {
      if (image.width > image.height) {
        image = img.copyResize(image, width: 1024);
      } else {
        image = img.copyResize(image, height: 1024);
      }
    }

    return Uint8List.fromList(img.encodeJpg(image, quality: 85));
  }

  Future<String> parseRules(String plainText) async {
    if (_apiKey.isEmpty) throw Exception('GROQ_API_KEY is not configured.');

    final prompt = '''
You are a compliance rule parser. Convert the following plain-English policy text into a strict JSON schema with these fields:
- required_fields (list of strings exactly as they should appear)
- forbidden_words (list of strings that must not appear)
- min_amount (number or null)
- requires_signature (bool)
- requires_date (bool)
- custom_checks (list of plain-English rule strings for any other specific logic)

Return ONLY valid JSON. No markdown formatting, no explanation.

Policy Text: "$plainText"
''';

    final response = await http.post(
      Uri.parse(_baseUrl),
      headers: {
        'Authorization': 'Bearer $_apiKey',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'model': 'llama-3.3-70b-versatile',
        'messages': [
          {'role': 'user', 'content': prompt}
        ],
        'response_format': {'type': 'json_object'},
        'temperature': 0.1,
      }),
    );

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);
      String content = decoded['choices'][0]['message']['content'].trim();
      
      if (content.contains('```')) {
        final regExp = RegExp(r'```json?\s*([\s\S]*?)\s*```', multiLine: true);
        final match = regExp.firstMatch(content);
        final contentMatch = match?.group(1);
        if (contentMatch != null) {
          content = contentMatch.trim();
        } else {
          content = content.replaceAll('```json', '').replaceAll('```', '').trim();
        }
      }
      return content;
    } else {
      throw Exception('Groq Parsing Error (${response.statusCode}): ${response.body}');
    }
  }

  // SENTINEL: Performs a high-precision document audit with detailed metadata tracing for the audit trail
  Future<VerificationReport> analyzeDocument(
      Uint8List fileBytes, String mimeType, RulesModel activeRules) async {
    
    final startTime = DateTime.now();

    if (_apiKey.isEmpty) {
      return VerificationReport(isPass: false, violatedClauses: [
        ViolatedClause(
          title: 'Guardian Offline',
          subtitle: 'System environment variable GROQ_API_KEY is missing. Access denied.',
        )
      ]);
    }

    Uint8List optimizedBytes;
    String finalMimeType = mimeType;
    try {
      optimizedBytes = _optimizeImage(fileBytes);
      finalMimeType = 'image/jpeg';
    } catch (e) {
      optimizedBytes = fileBytes;
    }

    final String base64Image = base64Encode(optimizedBytes);
    final String dataUrl = 'data:$finalMimeType;base64,$base64Image';

    final prompt = '''
You are "The Sentinel," an elite automated compliance verification agent. 
Your mission is to perform a high-precision audit of the provided document image and output the results in JSON format.

--- COMPLIANCE PROTOCOL (STRUCTURED JSON) ---
Enforce the following rules strictly:
${activeRules.parsedRulesJson}

--- GLOBAL SCANNING REQUIREMENTS ---
1. Identify Document Type.
2. Check for physical signatures and official stamps.
3. Verify dates and monetary amounts.
4. If a required field from the JSON schema is missing, it is a fail.
5. If forbidden words from the JSON schema appear, it is a fail.

--- GENERIC FALLBACKS (If JSON is empty) ---
- If Invoice: Total must be > 0.
- If Contract: Must be signed.

Output a valid JSON response ONLY:
{
  "isPass": true/false,
  "confidenceScore": 0.0 to 1.0,
  "documentType": "String",
  "violatedClauses": [
    {
      "title": "Tactical breach title",
      "subtitle": "Detailed explanation of why it failed (use markdown for emphasis)"
    }
  ]
}
''';

    try {
      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: {
          'Authorization': 'Bearer $_apiKey',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'model': _model,
          'messages': [
            {
              'role': 'user',
              'content': [
                {'type': 'text', 'text': prompt},
                {
                  'type': 'image_url',
                  'image_url': {'url': dataUrl}
                }
              ]
            }
          ],
          'response_format': {'type': 'json_object'},
          'temperature': 0.1,
        }),
      );

      final processingTime = DateTime.now().difference(startTime).inMilliseconds;

      if (response.statusCode == 200) {
        final decodedResponse = jsonDecode(response.body);
        String content = decodedResponse['choices'][0]['message']['content'];
        
        if (content.contains('```')) {
          final regExp = RegExp(r'```json?\s*([\s\S]*?)\s*```', multiLine: true);
          final match = regExp.firstMatch(content);
          final contentMatch = match?.group(1);
          if (contentMatch != null) {
            content = contentMatch.trim();
          } else {
            content = content.replaceAll('```json', '').replaceAll('```', '').trim();
          }
        }
        
        final jsonResult = jsonDecode(content);
        return VerificationReport.fromJson(
          jsonResult, 
          rawResponse: response.body,
          time: processingTime,
          model: _model
        );
      } else {
        return VerificationReport(isPass: false, violatedClauses: [
          ViolatedClause(title: "Analysis Failed", subtitle: "HTTP ${response.statusCode}: ${response.body}")
        ]);
      }
    } catch (e) {
      return VerificationReport(isPass: false, violatedClauses: [
        ViolatedClause(title: "Analysis Failed", subtitle: e.toString())
      ]);
    }
  }
}
