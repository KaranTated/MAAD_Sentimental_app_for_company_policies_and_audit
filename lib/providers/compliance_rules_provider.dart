import 'package:flutter/material.dart';

class ComplianceRulesProvider extends ChangeNotifier {
  String _rawPolicyText = 'All invoices must have a total amount greater than \$0.';
  String _parsedRulesJson = '{}';

  String get rawPolicyText => _rawPolicyText;
  String get parsedRulesJson => _parsedRulesJson;

  void updateRules(String raw, String json) {
    _rawPolicyText = raw;
    _parsedRulesJson = json;
    notifyListeners();
  }
}
