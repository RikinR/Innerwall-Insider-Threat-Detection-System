class Employee {
  final String userId;
  final String name;
  final String email;
  final String role;
  final String organization;
  final String status;
  final DateTime employedDate;
  final String avatarUrl;
  final Map<String, dynamic>? aggregatedData;
  final List<dynamic>? predictionHistory;
  final Map<String, dynamic>? logonData;

  const Employee({
    required this.userId,
    required this.name,
    required this.email,
    required this.role,
    required this.organization,
    required this.status,
    required this.employedDate,
    required this.avatarUrl,
    this.aggregatedData,
    this.predictionHistory,
    this.logonData,
  });

  factory Employee.fromJson(Map<String, dynamic> json) {
    return Employee(
      userId: json['user_id'] ?? json['userId'] ?? '',
      name: json['name'] ?? 'Unknown User',
      email: json['email'] ?? '',
      role: json['role'] ?? 'Employee',
      organization: json['organization'] ?? 'Company',
      status: json['status'] ?? 'active',
      employedDate: DateTime.parse(json['employedDate'] ?? DateTime.now().toString()),
      avatarUrl: json['avatarUrl'] ?? generateAvatarUrl(json['user_id'] ?? ''),
      aggregatedData: json['aggregated_data'] ?? json['aggregatedData'],
      predictionHistory: json['prediction_history'] ?? [],
      logonData: json['logon_data'] ?? {},
    );
  }

  static String generateAvatarUrl(String userId) {
    return 'https://ui-avatars.com/api/?name=${Uri.encodeComponent(userId)}&background=79D1C5&color=fff&bold=true';
  }

  double getThreatScore() {
    // First try to get score from aggregated data
    if (aggregatedData != null) {
      final score = aggregatedData!['threat_score'] ?? 
                    aggregatedData!['risk_score'];
      if (score != null) return score.toDouble();
    }
    
    // If not found in aggregated data, get from latest prediction
    if (predictionHistory != null && predictionHistory!.isNotEmpty) {
      // Get the most recent prediction
      final latestPrediction = predictionHistory!.first;
      if (latestPrediction is Map<String, dynamic>) {
        final riskScore = latestPrediction['prediction']?['risk_score'];
        if (riskScore != null) return riskScore.toDouble();
      }
    }
    
    return 0.0;
  }

  String getVerdict() {
    if (predictionHistory != null && predictionHistory!.isNotEmpty) {
      final latestPrediction = predictionHistory!.first;
      if (latestPrediction is Map<String, dynamic>) {
        return latestPrediction['prediction']?['verdict'] ?? 'Unknown';
      }
    }
    return 'No Data';
  }

  String? getPredictionExplanation() {
    if (predictionHistory != null && predictionHistory!.isNotEmpty) {
      final latestPrediction = predictionHistory!.first;
      if (latestPrediction is Map<String, dynamic>) {
        final riskDrivers = latestPrediction['prediction']?['explanation']?['risk_drivers'] as List<dynamic>?;
        if (riskDrivers != null && riskDrivers.isNotEmpty) {
          // Get the top 3 risk drivers as narrative
          final topDrivers = riskDrivers.take(3);
          final narratives = topDrivers.map((driver) => 
            driver['narrative'] ?? 'No explanation available').toList();
          return narratives.join('\n');
        }
      }
    }
    return null;
  }

  List<Map<String, dynamic>> getPredictionTimeline() {
    if (predictionHistory == null) return [];
    
    final List<Map<String, dynamic>> timeline = [];
    for (var pred in predictionHistory!) {
      if (pred is Map<String, dynamic>) {
        final prediction = pred['prediction'] as Map<String, dynamic>?;
        timeline.add({
          'timestamp': pred['processed_at'] ?? DateTime.now().toString(),
          'score': (prediction?['risk_score'] ?? 0.0).toDouble(),
          'type': prediction?['verdict'] ?? 'Unknown',
          'prediction': prediction,
        });
      }
    }
    return timeline;
  }

  Map<String, int> getActivityMetrics() {
    if (logonData == null) return {'logons': 0, 'logoffs': 0};
    
    return {
      'logons': (logonData!['logon_events']?.length ?? 0) as int,
      'logoffs': (logonData!['shutdown_events']?.length ?? 0) as int,
    };
  }

  // Get recent prediction details for display
  Map<String, dynamic>? getLatestPredictionDetails() {
    if (predictionHistory != null && predictionHistory!.isNotEmpty) {
      final latestPrediction = predictionHistory!.first;
      if (latestPrediction is Map<String, dynamic>) {
        return latestPrediction['prediction'] as Map<String, dynamic>?;
      }
    }
    return null;
  }
}