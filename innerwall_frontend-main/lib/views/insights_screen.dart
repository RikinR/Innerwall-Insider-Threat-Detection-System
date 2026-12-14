import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:innerwall_frontend/models/employee_model.dart';
import 'package:innerwall_frontend/service/api_service.dart';

class InsightsScreenView extends StatefulWidget {
  const InsightsScreenView({super.key});

  @override
  State<InsightsScreenView> createState() => _InsightsScreenViewState();
}

class _InsightsScreenViewState extends State<InsightsScreenView> {
  Employee? _selectedEmployee;
  final TextEditingController _searchController = TextEditingController();
  List<Employee> _employees = [];
  List<Employee> _filteredEmployees = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadEmployees();
    _searchController.addListener(_onSearchChanged);
  }

  Future<void> _loadEmployees() async {
    setState(() => _isLoading = true);
    final employees = await ApiService.getAllEmployeesWithAggregatedData();
    setState(() {
      _employees = employees;
      _filteredEmployees = employees;
      _isLoading = false;
    });
  }

  void _onSearchChanged() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredEmployees = _employees
          .where(
            (emp) =>
                emp.name.toLowerCase().contains(query) ||
                emp.email.toLowerCase().contains(query) ||
                emp.role.toLowerCase().contains(query) ||
                emp.organization.toLowerCase().contains(query) ||
                emp.userId.toLowerCase().contains(query),
          )
          .toList();
    });
  }

  void _showEmployeeProfile(Employee employee) async {
    setState(() {
      _selectedEmployee = employee;
    });

    // Load detailed data
    final detailedEmployee = await ApiService.getEmployeeDetails(
      employee.userId,
    );
    setState(() {
      _selectedEmployee = detailedEmployee;
    });
  }

  void _closeProfile() {
    setState(() {
      _selectedEmployee = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final screenWidth = constraints.maxWidth;
          final isMobile = screenWidth < 600;

          if (_selectedEmployee != null && isMobile) {
            return _buildEmployeeProfile(_selectedEmployee!, isMobile);
          }

          return Stack(
            children: [
              // Main Content
              SafeArea(
                child: Column(
                  children: [
                    // Header Section
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isMobile ? 16 : 24,
                        vertical: isMobile ? 16 : 20,
                      ),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black12,
                            blurRadius: 4,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: isMobile
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  "Employee Monitoring",
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                _buildSearchBar(isMobile),
                                const SizedBox(height: 16),
                                _buildStatsOverview(),
                              ],
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  "Employee Monitoring Dashboard",
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Row(
                                  children: [
                                    _buildSearchBar(isMobile),
                                    const SizedBox(width: 20),
                                    IconButton(
                                      icon: const Icon(Icons.refresh),
                                      onPressed: _loadEmployees,
                                      tooltip: 'Refresh Data',
                                    ),
                                  ],
                                ),
                              ],
                            ),
                    ),

                    // Content Section
                    Expanded(
                      child: _isLoading
                          ? const Center(child: CircularProgressIndicator())
                          : SingleChildScrollView(
                              padding: EdgeInsets.all(isMobile ? 16 : 24),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Threat Overview Chart
                                  if (!isMobile) _buildThreatOverviewChart(),
                                  if (!isMobile) const SizedBox(height: 20),

                                  // Employees Table
                                  Container(
                                    padding: EdgeInsets.all(isMobile ? 12 : 16),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withAlpha(12),
                                          blurRadius: 10,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              "Employees (${_filteredEmployees.length})",
                                              style: TextStyle(
                                                fontSize: isMobile ? 16 : 18,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            Row(
                                              children: [
                                                Text(
                                                  "Total Threat Score: ${_calculateTotalThreatScore().toStringAsFixed(1)}",
                                                  style: TextStyle(
                                                    color: Colors.red,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 20),
                                        if (isMobile) ..._buildMobileTable(),
                                        if (!isMobile) ..._buildDesktopTable(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ],
                ),
              ),

              // Profile Overlay for larger screens
              if (_selectedEmployee != null && !isMobile)
                Positioned.fill(
                  child: Container(
                    color: Colors.black54,
                    child: Center(
                      child: SizedBox(
                        width: screenWidth * 0.6,
                        height: screenWidth * 0.8,
                        child: _buildEmployeeProfile(
                          _selectedEmployee!,
                          isMobile,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStatsOverview() {
    final highRisk = _employees.where((e) => e.getThreatScore() > 70).length;
    final mediumRisk = _employees
        .where((e) => e.getThreatScore() > 30 && e.getThreatScore() <= 70)
        .length;
    final lowRisk = _employees.where((e) => e.getThreatScore() <= 30).length;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _buildStatItem('High Risk', highRisk, Colors.red),
        _buildStatItem('Medium Risk', mediumRisk, Colors.orange),
        _buildStatItem('Low Risk', lowRisk, Colors.green),
      ],
    );
  }

  Widget _buildStatItem(String label, int count, Color color) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: color.withAlpha(25),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }

  Widget _buildThreatOverviewChart() {
    final List<FlSpot> spots = [];

    for (int i = 0; i < _employees.length && i < 10; i++) {
      spots.add(FlSpot(i.toDouble(), _employees[i].getThreatScore()));
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(12),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Threat Score Distribution",
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 200,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: spots.length.toDouble() - 1,
                minY: 0,
                maxY: 100,
                gridData: FlGridData(show: true),
                titlesData: FlTitlesData(
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        return Text('${value.toInt()}%');
                      },
                    ),
                  ),
                ),
                borderData: FlBorderData(show: true),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    color: Colors.red,
                    barWidth: 3,
                    belowBarData: BarAreaData(
                      show: true,
                      color: Colors.red.withAlpha(25),
                    ),
                    dotData: FlDotData(show: true),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  double _calculateTotalThreatScore() {
    return _filteredEmployees.fold(
      0.0,
      (sum, emp) => sum + emp.getThreatScore(),
    );
  }

  Widget _buildSearchBar(bool isMobile) {
    return Container(
      width: isMobile ? double.infinity : 260,
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F2F5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.search, size: 20, color: Colors.grey),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: "Search by name, email, or role...",
                border: InputBorder.none,
                hintStyle: TextStyle(color: Colors.grey),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildMobileTable() {
    return [
      ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        itemCount: _filteredEmployees.length,
        separatorBuilder: (context, index) => const Divider(height: 24),
        itemBuilder: (context, index) =>
            _buildMobileListItem(_filteredEmployees[index]),
      ),
    ];
  }

  Widget _buildMobileListItem(Employee employee) {
    return GestureDetector(
      onTap: () => _showEmployeeProfile(employee),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFF9F9F9),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: Colors.grey.shade300,
                  backgroundImage: NetworkImage(employee.avatarUrl),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        employee.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        employee.email,
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              employee.role,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            Text(
              employee.organization,
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 8),
            // Update the threat score display section in _buildMobileListItem
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _getThreatColor(
                          employee.getThreatScore(),
                        ).withAlpha(25),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        "${employee.getThreatScore().toStringAsFixed(1)}%",
                        style: TextStyle(
                          color: _getThreatColor(employee.getThreatScore()),
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Verdict: ${employee.getVerdict()}",
                      style: TextStyle(
                        fontSize: 10,
                        color: employee.getVerdict() == 'Safe'
                            ? Colors.green
                            : Colors.red,
                      ),
                    ),
                  ],
                ),
                Text(
                  "${employee.employedDate.day}/${employee.employedDate.month}/${employee.employedDate.year}",
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildDesktopTable() {
    return [
      SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: Table(
          columnWidths: const {
            0: FlexColumnWidth(3),
            1: FlexColumnWidth(3),
            2: FlexColumnWidth(2),
            3: FlexColumnWidth(2),
            4: FlexColumnWidth(1),
          },
          children: [
            _buildHeaderRow(),
            ...List.generate(
              _filteredEmployees.length,
              (index) => _buildDataRow(_filteredEmployees[index]),
            ),
          ],
        ),
      ),
    ];
  }

  TableRow _buildHeaderRow() {
    return TableRow(
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        border: Border(bottom: BorderSide(color: Colors.grey.shade300)),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            "EMPLOYEE",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            "ROLE & ORGANIZATION",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            "THREAT SCORE",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            "EMPLOYED SINCE",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            "ACTION",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ),
      ],
    );
  }

  TableRow _buildDataRow(Employee employee) {
    return TableRow(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.grey.shade100)),
      ),
      children: [
        GestureDetector(
          onTap: () => _showEmployeeProfile(employee),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: Colors.grey.shade300,
                  backgroundImage: NetworkImage(employee.avatarUrl),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(employee.name, style: const TextStyle(fontSize: 16)),
                      Text(
                        employee.email,
                        style: TextStyle(color: Colors.grey, fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(employee.role, style: const TextStyle(fontSize: 16)),
              Text(
                employee.organization,
                style: TextStyle(color: Colors.grey, fontSize: 14),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _getThreatColor(employee.getThreatScore()).withAlpha(25),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              "${employee.getThreatScore().toStringAsFixed(1)}%",
              style: TextStyle(
                color: _getThreatColor(employee.getThreatScore()),
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            "${employee.employedDate.day}/${employee.employedDate.month}/${employee.employedDate.year}",
            style: const TextStyle(fontSize: 16),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: GestureDetector(
            onTap: () => _showEmployeeProfile(employee),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: const Color.fromARGB(255, 79, 209, 197),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                "View",
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmployeeProfile(Employee employee, bool isMobile) {
    final timelineData = employee.getPredictionTimeline();
    final activityMetrics = employee.getActivityMetrics();
    final predictionDetails = employee.getLatestPredictionDetails();
    final predictionExplanation = employee.getPredictionExplanation();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: isMobile
          ? AppBar(
              leading: IconButton(
                onPressed: _closeProfile,
                icon: const Icon(Icons.arrow_back),
              ),
              title: Text(employee.name),
              actions: [
                IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: () async {
                    final updated = await ApiService.getEmployeeDetails(
                      employee.userId,
                    );
                    setState(() => _selectedEmployee = updated);
                  },
                ),
              ],
            )
          : null,
      body: SingleChildScrollView(
        padding: isMobile ? const EdgeInsets.all(16) : const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isMobile) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Employee Details",
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
                  ),
                  Row(
                    children: [
                      _buildThreatIndicator(employee.getThreatScore()),
                      const SizedBox(width: 16),
                      IconButton(
                        icon: const Icon(Icons.close, size: 28),
                        onPressed: _closeProfile,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],

            // Profile Header with Threat Score
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withAlpha(25),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: isMobile ? 40 : 50,
                        backgroundImage: NetworkImage(employee.avatarUrl),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              employee.name,
                              style: TextStyle(
                                fontSize: isMobile ? 20 : 24,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              employee.email,
                              style: TextStyle(
                                fontSize: isMobile ? 14 : 16,
                                color: Colors.grey,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.withAlpha(25),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    employee.role.toUpperCase(),
                                    style: TextStyle(
                                      color: Colors.blue,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                _buildThreatIndicator(
                                  employee.getThreatScore(),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _buildThreatScoreMeter(employee.getThreatScore()),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Prediction Analysis Card - Full Width
            if (predictionExplanation != null && predictionDetails != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withAlpha(25),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "Threat Prediction Analysis",
                          style: TextStyle(
                            fontSize: isMobile ? 18 : 20,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: predictionDetails['verdict'] == 'Safe'
                                ? Colors.green.withAlpha(25)
                                : Colors.red.withAlpha(25),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: predictionDetails['verdict'] == 'Safe'
                                  ? Colors.green.withAlpha(100)
                                  : Colors.red.withAlpha(100),
                            ),
                          ),
                          child: Text(
                            predictionDetails['verdict'] ?? 'Unknown',
                            style: TextStyle(
                              color: predictionDetails['verdict'] == 'Safe'
                                  ? Colors.green
                                  : Colors.red,
                              fontWeight: FontWeight.bold,
                              fontSize: isMobile ? 14 : 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Risk Score Breakdown
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildPredictionStat(
                          "Risk Score",
                          "${predictionDetails['risk_score']?.toStringAsFixed(1) ?? '0.0'}",
                          Icons.analytics,
                          Colors.orange,
                          isMobile,
                        ),
                        _buildPredictionStat(
                          "Anomaly Score",
                          "${predictionDetails['anomaly_score']?.toStringAsFixed(1) ?? '0.0'}",
                          Icons.warning,
                          Colors.red,
                          isMobile,
                        ),
                        _buildPredictionStat(
                          "Threshold",
                          "${predictionDetails['threshold_used']?.toStringAsFixed(1) ?? '0.0'}",
                          Icons.bar_chart,
                          Colors.blue,
                          isMobile,
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),
                    const Divider(),
                    const SizedBox(height: 16),

                    // Prediction Explanation
                    Text(
                      "Risk Assessment",
                      style: TextStyle(
                        fontSize: isMobile ? 16 : 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.blue,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      predictionExplanation,
                      style: TextStyle(
                        fontSize: isMobile ? 14 : 16,
                        color: Colors.grey[700],
                        height: 1.5,
                      ),
                    ),

                    // Show detailed risk drivers if available
                    if (predictionDetails['explanation']?['risk_drivers'] !=
                        null) ...[
                      const SizedBox(height: 20),
                      Text(
                        "Top Risk Factors",
                        style: TextStyle(
                          fontSize: isMobile ? 16 : 18,
                          fontWeight: FontWeight.w600,
                          color: Colors.red,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ..._buildRiskDriversList(
                        predictionDetails['explanation']['risk_drivers'],
                        isMobile,
                      ),
                    ],
                  ],
                ),
              ),

            if (predictionExplanation != null && predictionDetails != null)
              const SizedBox(height: 24),

            // Stats Grid
            GridView.count(
              physics: const NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              crossAxisCount: isMobile ? 2 : 4,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              childAspectRatio: isMobile ? 1.2 : 1.1,
              children: [
                _buildStatCard(
                  "Threat Score",
                  "${employee.getThreatScore().toStringAsFixed(1)}%",
                  Icons.security,
                  _getThreatColor(employee.getThreatScore()),
                  isMobile,
                ),
                _buildStatCard(
                  "Logon Events",
                  "${activityMetrics['logons']}",
                  Icons.login,
                  Colors.blue,
                  isMobile,
                ),
                _buildStatCard(
                  "Logoff Events",
                  "${activityMetrics['logoffs']}",
                  Icons.logout,
                  Colors.orange,
                  isMobile,
                ),
                _buildStatCard(
                  "Predictions",
                  "${timelineData.length}",
                  Icons.analytics,
                  Colors.purple,
                  isMobile,
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Activity Timeline Chart
            if (timelineData.isNotEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withAlpha(25),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Threat Prediction Timeline",
                      style: TextStyle(
                        fontSize: isMobile ? 18 : 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: isMobile ? 150 : 200,
                      child: _buildTimelineChart(timelineData),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],

            // Detailed Information
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withAlpha(25),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Employee Information",
                    style: TextStyle(
                      fontSize: isMobile ? 18 : 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildInfoRow("Employee ID", employee.userId, isMobile),
                  _buildInfoRow("Role", employee.role, isMobile),
                  _buildInfoRow(
                    "Organization",
                    employee.organization,
                    isMobile,
                  ),
                  _buildInfoRow(
                    "Start Date",
                    "${employee.employedDate.day}/${employee.employedDate.month}/${employee.employedDate.year}",
                    isMobile,
                  ),
                  if (employee.aggregatedData != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      "Activity Metrics",
                      style: TextStyle(
                        fontSize: isMobile ? 16 : 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.blue,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ..._buildActivityMetrics(
                      employee.aggregatedData!,
                      isMobile,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Add these helper methods:

  Widget _buildPredictionStat(
    String title,
    String value,
    IconData icon,
    Color color,
    bool isMobile,
  ) {
    return Column(
      children: [
        Container(
          width: isMobile ? 40 : 50,
          height: isMobile ? 40 : 50,
          decoration: BoxDecoration(
            color: color.withAlpha(25),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: isMobile ? 24 : 28),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: isMobile ? 16 : 18,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          title,
          style: TextStyle(fontSize: isMobile ? 12 : 14, color: Colors.grey),
        ),
      ],
    );
  }

  List<Widget> _buildRiskDriversList(List<dynamic> riskDrivers, bool isMobile) {
    return riskDrivers.take(5).map((driver) {
      final impact = driver['impact_score'] as double? ?? 0;
      final narrative = driver['narrative'] as String? ?? 'No explanation';
      final value = driver['human_value'] as String? ?? 'N/A';
      final feature = driver['display_name'] as String? ?? 'Unknown';

      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    feature,
                    style: TextStyle(
                      fontSize: isMobile ? 14 : 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: impact < 0
                        ? Colors.green.withAlpha(25)
                        : Colors.red.withAlpha(25),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    impact.toStringAsFixed(2),
                    style: TextStyle(
                      color: impact < 0 ? Colors.green : Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              narrative,
              style: TextStyle(
                fontSize: isMobile ? 13 : 15,
                color: Colors.grey[700],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              "Value: $value",
              style: TextStyle(
                fontSize: isMobile ? 12 : 14,
                color: Colors.grey[600],
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  List<Widget> _buildActivityMetrics(Map<String, dynamic> data, bool isMobile) {
    final metrics = <Widget>[];

    // Key activity metrics from aggregated data
    final keyMetrics = {
      'Total Logins': data['total_logon_events'],
      'Unique PCs': data['logon_unique_pcs'],
      'After Hours Logins': data['after_hours_logons'],
      'Weekend Logins': data['weekend_logons'],
      'Web Visits': data['total_http_events'],
      'Unique URLs': data['unique_urls_visited'],
      'Email Count': data['total_emails'],
    };

    keyMetrics.forEach((label, value) {
      if (value != null) {
        metrics.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: isMobile ? 14 : 16,
                    color: Colors.grey[700],
                  ),
                ),
                Text(
                  value.toString(),
                  style: TextStyle(
                    fontSize: isMobile ? 14 : 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.blue,
                  ),
                ),
              ],
            ),
          ),
        );
      }
    });

    return metrics;
  }

  Widget _buildThreatIndicator(double score) {
    Color color;
    String level;

    if (score > 70) {
      color = Colors.red;
      level = 'HIGH';
    } else if (score > 30) {
      color = Colors.orange;
      level = 'MEDIUM';
    } else {
      color = Colors.green;
      level = 'LOW';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: color.withAlpha(25),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color, width: 1),
      ),
      child: Text(
        "$level RISK",
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildThreatScoreMeter(double score) {
    return Column(
      children: [
        LinearProgressIndicator(
          value: score / 100,
          backgroundColor: Colors.grey[200],
          color: _getThreatColor(score),
          minHeight: 10,
          borderRadius: BorderRadius.circular(5),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text("Threat Score", style: TextStyle(color: Colors.grey[600])),
            Text(
              "${score.toStringAsFixed(1)}%",
              style: TextStyle(
                color: _getThreatColor(score),
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTimelineChart(List<Map<String, dynamic>> timeline) {
    final spots = timeline
        .asMap()
        .map((index, data) {
          final score = data['score'] as double;
          return MapEntry(index, FlSpot(index.toDouble(), score));
        })
        .values
        .toList();

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: spots.isNotEmpty ? spots.length.toDouble() - 1 : 1,
        minY: 0,
        maxY: 100,
        gridData: FlGridData(show: true),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                return Text('${value.toInt()}%');
              },
            ),
          ),
        ),
        borderData: FlBorderData(show: true),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: Colors.red,
            barWidth: 2,
            belowBarData: BarAreaData(
              show: true,
              color: Colors.red.withAlpha(25),
            ),
            dotData: FlDotData(show: true),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
    String title,
    String value,
    IconData icon,
    Color color,
    bool isMobile,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withAlpha(25),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: isMobile ? 24 : 28),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: isMobile ? 18 : 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(fontSize: isMobile ? 12 : 14, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, bool isMobile) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: isMobile ? 14 : 16, color: Colors.grey),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: isMobile ? 14 : 16,
              fontWeight: FontWeight.w500,
            ),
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

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}
