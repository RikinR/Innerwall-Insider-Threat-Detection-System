import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:innerwall_frontend/models/employee_model.dart';
import 'package:innerwall_frontend/service/api_service.dart';

class HomeScreenView extends StatefulWidget {
  const HomeScreenView({super.key});

  @override
  State<HomeScreenView> createState() => _HomeScreenViewState();
}

class _HomeScreenViewState extends State<HomeScreenView> {
  List<Employee> _employees = [];
  bool _isLoading = true;
  Map<String, dynamic> _overallStats = {
    'totalEmployees': 0,
    'highRisk': 0,
    'totalThreatScore': 0,
    'avgThreatScore': 0,
  };

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final employees = await ApiService.getAllEmployeesWithAggregatedData();

    final highRiskCount = employees
        .where((e) => e.getThreatScore() > 70)
        .length;
    final totalThreatScore = employees.fold(
      0.0,
      (sum, e) => sum + e.getThreatScore(),
    );
    final avgThreatScore = employees.isNotEmpty
        ? totalThreatScore / employees.length
        : 0;

    setState(() {
      _employees = employees;
      _overallStats = {
        'totalEmployees': employees.length,
        'highRisk': highRiskCount,
        'totalThreatScore': totalThreatScore,
        'avgThreatScore': avgThreatScore,
      };
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isMobile = constraints.maxWidth < 850;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  // HEADER
                  _buildHeader(context),
                  const SizedBox(height: 30),

                  // Loading State
                  if (_isLoading)
                    const Center(child: CircularProgressIndicator())
                  else
                    // GRID LAYOUT
                    _buildResponsiveGrid(isMobile: isMobile),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 600;

    return Row(
      children: [
        Container(
          width: 55,
          height: 55,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.grey[300],
            border: Border.all(color: Colors.grey, width: 1),
          ),
          child: const Icon(Icons.security, size: 30, color: Colors.grey),
        ),
        const SizedBox(width: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Insider Threat Dashboard",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 4),
            Text(
              "Monitoring ${_overallStats['totalEmployees']} Employees",
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
        const Spacer(),
        if (!isMobile)
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: _loadData,
                tooltip: 'Refresh Data',
              ),
              const SizedBox(width: 20),
              _buildStatBadge(
                'High Risk',
                _overallStats['highRisk'],
                Colors.red,
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildStatBadge(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: color.withAlpha(25),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Text(
            '$count',
            style: TextStyle(color: color, fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 8),
          Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 14)),
        ],
      ),
    );
  }

  Widget _buildResponsiveGrid({required bool isMobile}) {
    return Column(
      children: [
        // Row 1: Overview Cards
        isMobile
            ? Column(
                children: [
                  _RiskDistributionCard(employees: _employees),
                  const SizedBox(height: 20),
                  _ThreatOverviewCard(overallStats: _overallStats),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(
                    flex: 2,
                    child: _RiskDistributionCard(employees: _employees),
                  ),
                  const SizedBox(width: 20),
                  Flexible(
                    flex: 3,
                    child: _ThreatOverviewCard(overallStats: _overallStats),
                  ),
                ],
              ),
        const SizedBox(height: 20),

        // Row 2: Activity & Details
        isMobile
            ? Column(
                children: [
                  _EmployeeActivityCard(employees: _employees),
                  const SizedBox(height: 20),
                  _TopRiskEmployeesCard(employees: _employees),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(child: _EmployeeActivityCard(employees: _employees)),
                  const SizedBox(width: 20),
                  Flexible(child: _TopRiskEmployeesCard(employees: _employees)),
                ],
              ),
      ],
    );
  }
}

// Card 1: Risk Distribution Pie Chart
class _RiskDistributionCard extends StatelessWidget {
  final List<Employee> employees;
  const _RiskDistributionCard({required this.employees});

  @override
  Widget build(BuildContext context) {
    final highRisk = employees.where((e) => e.getThreatScore() > 70).length;
    final mediumRisk = employees
        .where((e) => e.getThreatScore() > 30 && e.getThreatScore() <= 70)
        .length;
    final lowRisk = employees.where((e) => e.getThreatScore() <= 30).length;

    final total = employees.length;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: _cardStyle(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Risk Distribution",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: SizedBox(
                  height: 180,
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 40,
                      sections: [
                        PieChartSectionData(
                          value: highRisk.toDouble(),
                          color: Colors.red,
                          title:
                              '${((highRisk / total) * 100).toStringAsFixed(1)}%',
                          radius: 30,
                          titleStyle: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        PieChartSectionData(
                          value: mediumRisk.toDouble(),
                          color: Colors.orange,
                          title:
                              '${((mediumRisk / total) * 100).toStringAsFixed(1)}%',
                          radius: 30,
                          titleStyle: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        PieChartSectionData(
                          value: lowRisk.toDouble(),
                          color: Colors.green,
                          title:
                              '${((lowRisk / total) * 100).toStringAsFixed(1)}%',
                          radius: 30,
                          titleStyle: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildLegendItem('High Risk', highRisk, Colors.red),
                    _buildLegendItem('Medium Risk', mediumRisk, Colors.orange),
                    _buildLegendItem('Low Risk', lowRisk, Colors.green),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(String label, int count, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 14, color: Colors.grey[700]),
            ),
          ),
          Text(
            '$count',
            style: TextStyle(fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }
}

// Card 2: Threat Overview with Bar Chart
class _ThreatOverviewCard extends StatelessWidget {
  final Map<String, dynamic> overallStats;
  const _ThreatOverviewCard({required this.overallStats});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: _cardStyle(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Threat Overview",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildStatBox(
                "Total Employees",
                overallStats['totalEmployees'].toString(),
                Icons.people,
                Colors.blue,
              ),
              _buildStatBox(
                "High Risk",
                overallStats['highRisk'].toString(),
                Icons.warning,
                Colors.red,
              ),
              _buildStatBox(
                "Avg Threat",
                "${overallStats['avgThreatScore'].toStringAsFixed(1)}%",
                Icons.analytics,
                Colors.orange,
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            "Threat Score Trend",
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 150,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                barTouchData: BarTouchData(enabled: false),
                titlesData: FlTitlesData(
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'];
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            labels[value.toInt() % labels.length],
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        return Text(
                          '${value.toInt()}%',
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                gridData: FlGridData(show: true),
                borderData: FlBorderData(show: true),
                barGroups: [
                  BarChartGroupData(
                    x: 0,
                    barRods: [BarChartRodData(toY: 65, color: Colors.red)],
                  ),
                  BarChartGroupData(
                    x: 1,
                    barRods: [BarChartRodData(toY: 45, color: Colors.orange)],
                  ),
                  BarChartGroupData(
                    x: 2,
                    barRods: [BarChartRodData(toY: 70, color: Colors.red)],
                  ),
                  BarChartGroupData(
                    x: 3,
                    barRods: [BarChartRodData(toY: 35, color: Colors.orange)],
                  ),
                  BarChartGroupData(
                    x: 4,
                    barRods: [BarChartRodData(toY: 55, color: Colors.orange)],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatBox(String title, String value, IconData icon, Color color) {
    return Column(
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: color.withAlpha(25),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(title, style: const TextStyle(color: Colors.grey, fontSize: 12)),
      ],
    );
  }
}

// Card 3: Employee Activity Timeline
class _EmployeeActivityCard extends StatelessWidget {
  final List<Employee> employees;
  const _EmployeeActivityCard({required this.employees});

  @override
  Widget build(BuildContext context) {
    final recentActivity = employees
        .where(
          (emp) =>
              emp.predictionHistory != null &&
              emp.predictionHistory!.isNotEmpty,
        )
        .take(5)
        .toList();

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: _cardStyle(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Recent Activity",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 16),
          if (recentActivity.isEmpty)
            const Center(
              child: Text(
                "No recent activity detected",
                style: TextStyle(color: Colors.grey),
              ),
            )
          else
            Column(
              children: recentActivity.map((emp) {
                final lastPrediction = emp.predictionHistory?.first;
                final score = (lastPrediction?['prediction']?['score'] ?? 0)
                    .toDouble();
                final time = lastPrediction?['processed_at'] ?? 'Recently';

                return _buildActivityItem(emp, score, time);
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildActivityItem(Employee emp, double score, String time) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundImage: NetworkImage(emp.avatarUrl),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  emp.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                Text(
                  emp.role,
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _getThreatColor(score).withAlpha(25),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${score.toStringAsFixed(1)}%',
                  style: TextStyle(
                    color: _getThreatColor(score),
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(time, style: TextStyle(color: Colors.grey, fontSize: 10)),
            ],
          ),
        ],
      ),
    );
  }

  Color _getThreatColor(double score) {
    if (score > 70) return Colors.red;
    if (score > 30) return Colors.orange;
    return Colors.green;
  }
}

// Card 4: Top Risk Employees
class _TopRiskEmployeesCard extends StatelessWidget {
  final List<Employee> employees;
  const _TopRiskEmployeesCard({required this.employees});

  @override
  Widget build(BuildContext context) {
    final topRisky = employees
      ..sort((a, b) => b.getThreatScore().compareTo(a.getThreatScore()));
    final top5 = topRisky.take(5).toList();

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: _cardStyle(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Top Risk Employees",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 16),
          if (top5.isEmpty)
            const Center(
              child: Text(
                "No high-risk employees detected",
                style: TextStyle(color: Colors.grey),
              ),
            )
          else
            Column(
              children: top5.asMap().entries.map((entry) {
                final index = entry.key;
                final emp = entry.value;
                final score = emp.getThreatScore();

                return _buildRiskEmployeeItem(index + 1, emp, score);
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildRiskEmployeeItem(int rank, Employee emp, double score) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _getRankColor(rank),
              shape: BoxShape.circle,
            ),
            child: Text(
              '$rank',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(width: 12),
          CircleAvatar(
            radius: 20,
            backgroundImage: NetworkImage(emp.avatarUrl),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  emp.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                Text(
                  emp.role,
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
                const SizedBox(height: 4),
                Text(
                  "Verdict: ${emp.getVerdict()}",
                  style: TextStyle(
                    fontSize: 10,
                    color: emp.getVerdict() == 'Safe'
                        ? Colors.green
                        : Colors.red,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _getThreatColor(score).withAlpha(25),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${score.toStringAsFixed(1)}%',
                  style: TextStyle(
                    color: _getThreatColor(score),
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                emp.organization,
                style: TextStyle(color: Colors.grey, fontSize: 10),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _getRankColor(int rank) {
    switch (rank) {
      case 1:
        return Colors.red;
      case 2:
        return Colors.orange;
      case 3:
        return Colors.yellow.shade700;
      default:
        return Colors.grey;
    }
  }

  Color _getThreatColor(double score) {
    if (score > 70) return Colors.red;
    if (score > 30) return Colors.orange;
    return Colors.green;
  }
}

BoxDecoration _cardStyle() {
  return BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(20),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withAlpha(12),
        blurRadius: 10,
        offset: const Offset(0, 4),
      ),
    ],
  );
}
