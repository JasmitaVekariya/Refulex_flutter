import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../providers/auth_provider.dart';
import '../../theme/app_theme.dart';

class OwnerAnalyticsScreen extends StatefulWidget {
  const OwnerAnalyticsScreen({super.key});

  @override
  State<OwnerAnalyticsScreen> createState() => _OwnerAnalyticsScreenState();
}

class _OwnerAnalyticsScreenState extends State<OwnerAnalyticsScreen> {
  bool _isLoading = true;
  Map<String, dynamic> _analytics = {};
  List<Map<String, dynamic>> _recentOrders = [];

  @override
  void initState() {
    super.initState();
    _loadAnalytics();
  }

  Future<void> _loadAnalytics() async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.token;

      // Fetch all orders for the owner
      final ordersResponse = await http.get(
        Uri.parse('http://10.174.143.160:5001/api/orders/my'),
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      if (ordersResponse.statusCode == 200) {
        final ordersData = jsonDecode(ordersResponse.body);
        final orders = List<Map<String, dynamic>>.from(ordersData['orders'] ?? []);
        
        // Calculate real analytics from actual orders
        final analytics = _calculateAnalytics(orders);
        
        setState(() {
          _analytics = analytics;
          _recentOrders = orders.take(5).toList(); // Get 5 most recent orders
          _isLoading = false;
        });
      } else {
        // If API fails, show empty state
        setState(() {
          _analytics = {
            'totalOrders': 0,
            'totalRevenue': 0.0,
            'totalProfit': 0.0,
            'averageOrderValue': 0.0,
            'ordersThisMonth': 0,
            'revenueThisMonth': 0.0,
            'profitThisMonth': 0.0,
            'monthlyData': [],
          };
          _recentOrders = [];
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading analytics: $e');
      setState(() {
        _analytics = {
          'totalOrders': 0,
          'totalRevenue': 0.0,
          'totalProfit': 0.0,
          'averageOrderValue': 0.0,
          'ordersThisMonth': 0,
          'revenueThisMonth': 0.0,
          'profitThisMonth': 0.0,
          'monthlyData': [],
        };
        _recentOrders = [];
        _isLoading = false;
      });
    }
  }

  Map<String, dynamic> _calculateAnalytics(List<Map<String, dynamic>> orders) {
    if (orders.isEmpty) {
      return {
        'totalOrders': 0,
        'totalRevenue': 0.0,
        'totalProfit': 0.0,
        'averageOrderValue': 0.0,
        'ordersThisMonth': 0,
        'revenueThisMonth': 0.0,
        'profitThisMonth': 0.0,
        'monthlyData': [],
      };
    }

    // Calculate total metrics
    final totalOrders = orders.length;
    final totalRevenue = orders.fold<double>(0.0, (sum, order) => sum + (order['totalAmount']?.toDouble() ?? 0.0));
    final totalProfit = totalRevenue * 0.10; // 10% profit margin
    final averageOrderValue = totalOrders > 0 ? totalRevenue / totalOrders : 0.0;

    // Calculate this month's metrics
    final now = DateTime.now();
    final thisMonthOrders = orders.where((order) {
      final orderDate = DateTime.tryParse(order['createdAt'] ?? '') ?? DateTime(1970);
      return orderDate.year == now.year && orderDate.month == now.month;
    }).toList();

    final ordersThisMonth = thisMonthOrders.length;
    final revenueThisMonth = thisMonthOrders.fold<double>(0.0, (sum, order) => sum + (order['totalAmount']?.toDouble() ?? 0.0));
    final profitThisMonth = revenueThisMonth * 0.10;

    // Calculate monthly data for the last 6 months
    final monthlyData = _calculateMonthlyData(orders);

    return {
      'totalOrders': totalOrders,
      'totalRevenue': totalRevenue,
      'totalProfit': totalProfit,
      'averageOrderValue': averageOrderValue,
      'ordersThisMonth': ordersThisMonth,
      'revenueThisMonth': revenueThisMonth,
      'profitThisMonth': profitThisMonth,
      'monthlyData': monthlyData,
    };
  }

  List<Map<String, dynamic>> _calculateMonthlyData(List<Map<String, dynamic>> orders) {
    final now = DateTime.now();
    final monthlyData = <Map<String, dynamic>>[];
    
    // Get data for last 6 months
    for (int i = 5; i >= 0; i--) {
      final monthDate = DateTime(now.year, now.month - i, 1);
      final monthOrders = orders.where((order) {
        final orderDate = DateTime.tryParse(order['createdAt'] ?? '') ?? DateTime(1970);
        return orderDate.year == monthDate.year && orderDate.month == monthDate.month;
      }).toList();

      final revenue = monthOrders.fold<double>(0.0, (sum, order) => sum + (order['totalAmount']?.toDouble() ?? 0.0));
      final profit = revenue * 0.10;

      monthlyData.add({
        'month': _getMonthName(monthDate.month),
        'revenue': revenue,
        'profit': profit,
      });
    }

    return monthlyData;
  }

  String _getMonthName(int month) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return months[month - 1];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('Analytics'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadAnalytics,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text(
                    'Loading analytics...',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadAnalytics,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    const Text(
                      'Business Analytics',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Track your fuel station performance and profits',
                      style: TextStyle(
                        fontSize: 16,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Key Metrics Cards
                    _buildMetricsRow(),
                    const SizedBox(height: 24),

                    // Additional Metrics
                    _buildAdditionalMetrics(),
                    const SizedBox(height: 24),

                    // Revenue Chart
                    _buildRevenueChart(),
                    const SizedBox(height: 24),

                    // Monthly Performance
                    _buildMonthlyPerformance(),
                    const SizedBox(height: 24),

                    // Profit Analysis
                    _buildProfitAnalysis(),
                    const SizedBox(height: 24),

                    // Recent Orders
                    _buildRecentOrders(),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildMetricsRow() {
    return Row(
      children: [
        Expanded(
          child: _buildMetricCard(
            'Total Orders',
            _analytics['totalOrders']?.toString() ?? '0',
            Icons.shopping_cart_outlined,
            AppTheme.primaryColor,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _buildMetricCard(
            'Total Revenue',
            '\$${_analytics['totalRevenue']?.toStringAsFixed(2) ?? '0.00'}',
            Icons.attach_money,
            AppTheme.successColor,
          ),
        ),
      ],
    );
  }

  Widget _buildAdditionalMetrics() {
    return Row(
      children: [
        Expanded(
          child: _buildMetricCard(
            'Total Profit',
            '\$${_analytics['totalProfit']?.toStringAsFixed(2) ?? '0.00'}',
            Icons.trending_up,
            AppTheme.warningColor,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _buildMetricCard(
            'Avg Order Value',
            '\$${_analytics['averageOrderValue']?.toStringAsFixed(2) ?? '0.00'}',
            Icons.analytics,
            AppTheme.infoColor,
          ),
        ),
      ],
    );
  }

  Widget _buildProfitAnalysis() {
    final totalRevenue = _analytics['totalRevenue']?.toDouble() ?? 0.0;
    final totalProfit = _analytics['totalProfit']?.toDouble() ?? 0.0;
    final profitMargin = totalRevenue > 0 ? (totalProfit / totalRevenue * 100) : 0.0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.pie_chart,
                  color: AppTheme.primaryColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Text(
                  'Profit Analysis',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _buildProfitItem(
                    'Profit Margin',
                    '${profitMargin.toStringAsFixed(1)}%',
                    Icons.percent,
                    AppTheme.successColor,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildProfitItem(
                    'Revenue',
                    '\$${totalRevenue.toStringAsFixed(2)}',
                    Icons.attach_money,
                    AppTheme.primaryColor,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildProfitItem(
                    'Profit',
                    '\$${totalProfit.toStringAsFixed(2)}',
                    Icons.trending_up,
                    AppTheme.warningColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Container(
              height: 8,
              decoration: BoxDecoration(
                color: AppTheme.lightGray,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: (profitMargin * 10).round(),
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppTheme.successColor,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: (100 - profitMargin * 10).round(),
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppTheme.lightGray,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Profit represents ${profitMargin.toStringAsFixed(1)}% of total revenue',
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfitItem(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard(String title, String value, IconData icon, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 24),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              value,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRevenueChart() {
    final monthlyData = List<Map<String, dynamic>>.from(_analytics['monthlyData'] ?? []);
    
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.trending_up,
                  color: AppTheme.primaryColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Text(
                  'Revenue & Profit Trend',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Container(
              height: 200,
              child: monthlyData.isEmpty
                  ? const Center(
                      child: Text(
                        'No data available',
                        style: TextStyle(color: AppTheme.textMuted),
                      ),
                    )
                  : _buildSimpleChart(monthlyData),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSimpleChart(List<Map<String, dynamic>> data) {
    return CustomPaint(
      size: const Size(double.infinity, 200),
      painter: SimpleChartPainter(data),
    );
  }

  Widget _buildMonthlyPerformance() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.calendar_month,
                  color: AppTheme.primaryColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Text(
                  'This Month',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _buildStatItem(
                    'Orders',
                    _analytics['ordersThisMonth']?.toString() ?? '0',
                    Icons.shopping_cart,
                    AppTheme.infoColor,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildStatItem(
                    'Revenue',
                    '\$${_analytics['revenueThisMonth']?.toStringAsFixed(2) ?? '0.00'}',
                    Icons.attach_money,
                    AppTheme.successColor,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildStatItem(
                    'Profit',
                    '\$${_analytics['profitThisMonth']?.toStringAsFixed(2) ?? '0.00'}',
                    Icons.trending_up,
                    AppTheme.warningColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentOrders() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.history,
                  color: AppTheme.primaryColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Text(
                  'Recent Orders',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _recentOrders.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Text(
                        'No recent orders',
                        style: TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  )
                : Column(
                    children: _recentOrders.map((order) => _buildOrderItem(order)).toList(),
                  ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderItem(Map<String, dynamic> order) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.lightGray,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              Icons.shopping_cart,
              color: AppTheme.primaryColor,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  order['customer']?['name'] ?? 'Unknown Customer',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Order #${order['id']?.toString().substring(0, 8) ?? 'N/A'}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${order['litres']?.toString() ?? '0'} litres',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '\$${order['totalAmount']?.toStringAsFixed(2) ?? '0.00'}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.getStatusColor(order['status'] ?? 'pending').withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  order['status']?.toString().toUpperCase() ?? 'PENDING',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.getStatusColor(order['status'] ?? 'pending'),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _formatDate(order['createdAt']),
                style: const TextStyle(
                  fontSize: 10,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'N/A';
    try {
      final date = DateTime.parse(dateString);
      return '${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return 'N/A';
    }
  }
}

class SimpleChartPainter extends CustomPainter {
  final List<Map<String, dynamic>> data;

  SimpleChartPainter(this.data);

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final paint = Paint()
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final maxRevenue = data.map((e) => e['revenue'] as double).reduce((a, b) => a > b ? a : b);
    final maxProfit = data.map((e) => e['profit'] as double).reduce((a, b) => a > b ? a : b);
    final maxValue = maxRevenue > maxProfit ? maxRevenue : maxProfit;

    final width = size.width;
    final height = size.height;
    final stepX = width / (data.length - 1);

    // Draw revenue line
    paint.color = AppTheme.primaryColor;
    final revenuePath = Path();
    for (int i = 0; i < data.length; i++) {
      final x = i * stepX;
      final y = height - (data[i]['revenue'] as double) / maxValue * height;
      
      if (i == 0) {
        revenuePath.moveTo(x, y);
      } else {
        revenuePath.lineTo(x, y);
      }
    }
    canvas.drawPath(revenuePath, paint);

    // Draw profit line
    paint.color = AppTheme.successColor;
    final profitPath = Path();
    for (int i = 0; i < data.length; i++) {
      final x = i * stepX;
      final y = height - (data[i]['profit'] as double) / maxValue * height;
      
      if (i == 0) {
        profitPath.moveTo(x, y);
      } else {
        profitPath.lineTo(x, y);
      }
    }
    canvas.drawPath(profitPath, paint);

    // Draw data points
    paint.style = PaintingStyle.fill;
    for (int i = 0; i < data.length; i++) {
      final x = i * stepX;
      final y = height - (data[i]['revenue'] as double) / maxValue * height;
      
      // Revenue points
      paint.color = AppTheme.primaryColor;
      canvas.drawCircle(Offset(x, y), 4, paint);
      
      // Profit points
      final profitY = height - (data[i]['profit'] as double) / maxValue * height;
      paint.color = AppTheme.successColor;
      canvas.drawCircle(Offset(x, profitY), 4, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
