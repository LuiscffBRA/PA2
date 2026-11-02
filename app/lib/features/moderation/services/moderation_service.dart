import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/report_model.dart';

class ModerationService extends ChangeNotifier {
  static final ModerationService _instance = ModerationService._internal();
  factory ModerationService() => _instance;

  ModerationService._internal();

  final List<ReportModel> _reports = [];
  final Set<String> _reportedKeys = {};

  List<ReportModel> get reports => List.unmodifiable(_reports);

  /// Verifica se o usuário já denunciou determinado item
  bool hasReported({required String reporterId, required String targetId}) {
    return _reportedKeys.contains('${reporterId}_$targetId');
  }

  /// Submete uma nova denúncia de postagem ou perfil (Onda 5)
  Future<ReportModel> submitReport({
    required String reporterId,
    required ReportTargetType targetType,
    required String targetId,
    required String targetTitle,
    required String reason,
    String? description,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw Exception('Selecione ou informe um motivo válido para a denúncia.');
    }

    if (hasReported(reporterId: reporterId, targetId: targetId)) {
      throw Exception('Você já enviou uma denúncia para este item. Nossa equipe está analisando.');
    }

    final report = ReportModel(
      id: 'rep_${DateTime.now().millisecondsSinceEpoch}',
      reporterId: reporterId,
      targetType: targetType,
      targetId: targetId,
      targetTitle: targetTitle.trim(),
      reason: cleanReason,
      description: description?.trim(),
      createdAt: DateTime.now(),
    );

    _reports.add(report);
    _reportedKeys.add('${reporterId}_$targetId');
    notifyListeners();

    try {
      final client = Supabase.instance.client;
      await client.from('reports').insert(report.toJson());
    } catch (e) {
      debugPrint('Aviso Supabase (Denúncia em fallback): $e');
    }

    return report;
  }

  @visibleForTesting
  void reset() {
    _reports.clear();
    _reportedKeys.clear();
    notifyListeners();
  }
}
