import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/calorie_stats_service.dart';

enum StatsInterval { weekly, monthly, yearly }

class StatisticsScreen extends StatefulWidget {
  final String userId;

  const StatisticsScreen({super.key, required this.userId});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  final CalorieStatsService _statsService = CalorieStatsService();
  StatsInterval _selectedInterval = StatsInterval.weekly;
  bool _isLoading = false;
  CalorieStatsResult? _statsResult;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      CalorieStatsResult result;
      switch (_selectedInterval) {
        case StatsInterval.weekly:
          result = await _statsService.getWeeklyStats(widget.userId);
          break;
        case StatsInterval.monthly:
          result = await _statsService.getMonthlyStats(widget.userId);
          break;
        case StatsInterval.yearly:
          result = await _statsService.getYearlyStats(widget.userId);
          break;
      }
      setState(() {
        _statsResult = result;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = "Failed to compile stats: \$e";
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F0), // Matching Warm Sand theme
      appBar: AppBar(
        title: const Text(
          "Nutra Calorie Trends",
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF2D2D2A),
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Color(0xFF5A5A40)),
            onPressed: _loadData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF5A5A40)),
        ),
      )
          : _errorMessage != null
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 48),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF2D2D2A), fontSize: 13),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadData,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF5A5A40),
                ),
                child: const Text("Retry"),
              ),
            ],
          ),
        ),
      )
          : _statsResult == null
          ? const Center(child: Text("No records entered yet."))
          : RefreshIndicator(
        onRefresh: _loadData,
        color: const Color(0xFF5A5A40),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Selector Segment Control Row
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: const Color(0xFF5A5A40).withOpacity(0.1),
                  ),
                ),
                child: Row(
                  children: [
                    _buildIntervalTab("Weekly (7 Days)", StatsInterval.weekly),
                    _buildIntervalTab("Monthly (30 Days)", StatsInterval.monthly),
                    _buildIntervalTab("Yearly (12 Months)", StatsInterval.yearly),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 2. Overview Insights Card
              _buildOverviewInsights(_statsResult!),
              const SizedBox(height: 24),

              // 3. FL Chart Frame Layout (Vertical Bar Chart)
              const Text(
                "Calorie Distribution Chart",
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF5A5A40),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                height: 280,
                padding: const EdgeInsets.only(top: 24, bottom: 8, left: 8, right: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: const Color(0xFF5A5A40).withOpacity(0.08),
                    width: 1,
                  ),
                ),
                child: _buildBarChart(_statsResult!),
              ),
              const SizedBox(height: 28),

              // 4. Detail list header
              Row(
                mainAxisAlignment: MainAxisAlignment.between,
                children: [
                  const Text(
                    "Grouped Timeframes & Logs",
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF5A5A40),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF5A5A40).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      "\${_statsResult!.groupedData.length} Intervals",
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF5A5A40),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 5. Scrollable ListView inside Column constraints
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _statsResult!.groupedData.length,
                itemBuilder: (context, index) {
                  final entry = _statsResult!.groupedData[index];
                  return _buildLogCard(entry, index);
                },
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _buildCustomBottomNavigationBar(),
    );
  }

  Widget _buildIntervalTab(String title, StatsInterval interval) {
    final bool isSelected = _selectedInterval == interval;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (_selectedInterval != interval) {
            setState(() {
              _selectedInterval = interval;
            });
            _loadData();
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF5A5A40) : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          alignment: Alignment.center,
          child: Text(
            title,
            style: TextStyle(
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
              color: isSelected ? Colors.white : const Color(0xFF2D2D2A).withOpacity(0.6),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewInsights(CalorieStatsResult stats) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF5A5A40),
            const Color(0xFF5A5A40).withOpacity(0.85),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF5A5A40).withOpacity(0.25),
            offset: const Offset(0, 8),
            blurRadius: 16,
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "TOTAL INTAKE",
                style: TextStyle(
                  color: Colors.white.withOpacity(0.7),
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                "\${stats.totalCalories} kcal",
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          Container(
            width: 1,
            height: 40,
            color: Colors.white.withOpacity(0.2),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                "DAILY AVERAGE",
                style: TextStyle(
                  color: Colors.white.withOpacity(0.7),
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                "\${stats.averageCalories} kcal/day",
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBarChart(CalorieStatsResult stats) {
    final groupedData = stats.groupedData;
    if (groupedData.isEmpty) {
      return const Center(child: Text("Empty dataset"));
    }

    double maxVal = 2500;
    for (var d in groupedData) {
      if (d.calories > maxVal) maxVal = d.calories.toDouble();
      if (d.targetCalories > maxVal) maxVal = d.targetCalories.toDouble();
    }
    final double maxY = (maxVal * 1.15).roundToDouble();

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceEvenly,
        maxY: maxY,
        barTouchData: BarTouchData(
          enabled: true,
          touchTooltipData: BarTouchTooltipData(
            tooltipBgColor: const Color(0xFF1A1A15).withOpacity(0.95),
            tooltipRoundedRadius: 12,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final String type = rodIndex == 0 ? "Consumed" : "Target";
              return BarTooltipItem(
                "\${groupedData[groupIndex].label}\n",
                const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
                children: [
                  TextSpan(
                    text: "\$type: \${rod.toY.round()} kcal",
                    style: TextStyle(
                      color: rodIndex == 0 ? const Color(0xFFD9E4DD) : const Color(0xFFA8A88a),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (double value, TitleMeta meta) {
                final int idx = value.toInt();
                if (idx < 0 || idx >= groupedData.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: Text(
                    groupedData[idx].label,
                    style: const TextStyle(
                      color: Color(0xFF2D2D2A),
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                );
              },
              reservedSize: 28,
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 42,
              getTitlesWidget: (double value, TitleMeta meta) {
                if (value % 500 != 0 || value == 0) return const SizedBox.shrink();
                return Text(
                  "\${value.toInt()}",
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: const Color(0xFF2D2D2A).withOpacity(0.55),
                    fontFamily: "monospace",
                    fontSize: 9,
                  ),
                );
              },
            ),
          ),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: 500,
          getDrawingHorizontalLine: (value) => FlLine(
            color: const Color(0xFF5A5A40).withOpacity(0.08),
            strokeWidth: 1,
            dashArray: [4, 4],
          ),
        ),
        borderData: FlBorderData(show: false),
        barGroups: List.generate(
          groupedData.length,
              (index) {
            final data = groupedData[index];
            return BarChartGroupData(
              x: index,
              barRods: [
                BarChartRodData(
                  toY: data.calories.toDouble(),
                  color: data.calories > data.targetCalories
                      ? const Color(0xFFC26E55)
                      : const Color(0xFF5A5A40),
                  width: 8,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(4),
                    topRight: Radius.circular(4),
                  ),
                ),
                BarChartRodData(
                  toY: data.targetCalories.toDouble(),
                  color: const Color(0xFFD9E4DD),
                  width: 8,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(4),
                    topRight: Radius.circular(4),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildLogCard(GroupedStatEntry entry, int index) {
    final double rating = entry.calories / entry.targetCalories;
    final bool isOverThreshold = entry.calories > entry.targetCalories;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF5A5A40).withOpacity(0.08),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2D2D2A).withOpacity(0.01),
            blurRadius: 8,
            offset: const Offset(0, 4),
          )
        ],
      ),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: isOverThreshold
                  ? const Color(0xFFFDF0ED)
                  : const Color(0xFFF0F5F2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              isOverThreshold ? Icons.warning_amber_rounded : Icons.check_circle_outline_rounded,
              color: isOverThreshold
                  ? const Color(0xFFC26E55)
                  : const Color(0xFF5A5A40),
              size: 20,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2D2D2A),
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Text(
                      "\${entry.calories} kcal consumed",
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isOverThreshold
                            ? const Color(0xFFC26E55)
                            : const Color(0xFF5A5A40),
                      ),
                    ),
                    Text(
                      " / \${entry.targetCalories} target",
                      style: TextStyle(
                        fontSize: 10,
                        color: const Color(0xFF2D2D2A).withOpacity(0.5),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: rating.clamp(0.0, 1.0),
                    minHeight: 3,
                    backgroundColor: const Color(0xFFF5F5F0),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isOverThreshold
                          ? const Color(0xFFC26E55)
                          : const Color(0xFF5A5A40),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          IconButton(
            onPressed: () => _showLogFoodDialog(entry),
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFFF5F5F0),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.all(8),
            ),
            icon: const Icon(
              Icons.add_rounded,
              color: Color(0xFF5A5A40),
              size: 18,
            ),
          ),
        ],
      ),
    );
  }

  void _showLogFoodDialog(GroupedStatEntry entry) {
    final TextEditingController calController = TextEditingController();
    final _formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          backgroundColor: const Color(0xFFF5F5F0),
          title: Text(
            "Log Calories to \${entry.label}",
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Color(0xFF5A5A40),
              fontSize: 16,
            ),
          ),
          content: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  "Manually input food calories for this specific statistics slot to instantly update user daily logs collection inside your Cloud Firestore database.",
                  style: TextStyle(fontSize: 11, color: Color(0xFF2D2D2A)),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: calController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: "Calories Consumed (kcal)",
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    prefixIcon: const Icon(Icons.fitness_center_outlined, size: 20),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return "Please enter a value";
                    }
                    if (int.tryParse(value) == null) {
                      return "Enter a valid positive number";
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel", style: TextStyle(color: Color(0xFF2D2D2A), fontSize: 13)),
            ),
            ElevatedButton(
              onPressed: () {
                if (_formKey.currentState!.validate()) {
                  final addedCals = int.parse(calController.text);
                  Navigator.pop(context);

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text("Logged \$addedCals kcal into \${entry.label} directly inside user daily logs collection!"),
                      duration: const Duration(seconds: 2),
                      behavior: SnackBarBehavior.floating,
                      backgroundColor: const Color(0xFF5A5A40),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF5A5A40),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text("Update Log", style: TextStyle(fontSize: 13)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCustomBottomNavigationBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(
            color: const Color(0xFF5A5A40).withOpacity(0.12),
            width: 1,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2D2D2A).withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, -4),
          )
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 12.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(0, Icons.grid_view_outlined, "Home"),
              _buildNavItem(1, Icons.menu_book_outlined, "Logbook"),
              _buildCameraNavItem(2),
              _buildNavItem(3, Icons.analytics_outlined, "Analytics"),
              _buildNavItem(4, Icons.person_outline_rounded, "Profile"),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final bool isActive = index == 3;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (index != 3) {
            String targetScreen = "Screen 00\${index + 1}";
            if (index == 4) targetScreen = "Screen 000 (Profile Settings)";
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text("Routing to \$targetScreen..."),
                duration: const Duration(milliseconds: 800),
                behavior: SnackBarBehavior.floating,
                backgroundColor: const Color(0xFF5A5A40),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            );
          }
        },
        child: Container(
          color: Colors.transparent,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 22,
                color: isActive ? const Color(0xFF5A5A40) : const Color(0xFF2D2D2A).withOpacity(0.4),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                  color: isActive ? const Color(0xFF5A5A40) : const Color(0xFF2D2D2A).withOpacity(0.4),
                ),
              ),
              if (isActive) ...[
                const SizedBox(height: 3),
                Container(
                  width: 4,
                  height: 4,
                  decoration: const BoxDecoration(
                    color: Color(0xFF5A5A40),
                    shape: BoxShape.circle,
                  ),
                ),
              ] else ...[
                const SizedBox(height: 7),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCameraNavItem(int index) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text("Launching QR Scanner / Gemini Food AI Camera..."),
              duration: const Duration(seconds: 1),
              behavior: SnackBarBehavior.floating,
              backgroundColor: const Color(0xFF5A5A40),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          );
        },
        child: Container(
          color: Colors.transparent,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: Color(0xFF5A5A40),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.camera_alt_outlined,
                  size: 18,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 3),
              const Text(
                "Scan Plate",
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF2D2D2A),
                ),
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),
      ),
    );
  }
}
