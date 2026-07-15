import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:attendance_app/features/auth/presentation/screens/login_screen.dart';
import 'package:attendance_app/features/attendance/presentation/screens/qr_screen.dart';

final supabase = Supabase.instance.client;

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _isLoading = false;
  String? _lastEvent;
  DateTime? _lastEventTime;
  List<Map<String, dynamic>> _todayRecords = [];

  @override
  void initState() {
    super.initState();
    _loadTodayRecords();
  }

  Future<void> _loadTodayRecords() async {
    final user = supabase.auth.currentUser;
    if (user == null) return;

    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);

    try {
      final records = await supabase
          .from('attendance_records')
          .select()
          .eq('employee_id', user.id)
          .gte('timestamp', startOfDay.toIso8601String())
          .order('timestamp', ascending: false);

      setState(() {
        _todayRecords = List<Map<String, dynamic>>.from(records);
        if (_todayRecords.isNotEmpty) {
          _lastEvent = _todayRecords.first['event_type'];
          _lastEventTime = DateTime.parse(_todayRecords.first['timestamp']);
        }
      });
    } catch (e) {
      debugPrint('Error loading records: $e');
    }
  }

  Future<void> _checkIn() async {
    await _recordEvent('check_in');
  }

  Future<void> _checkOut() async {
    await _recordEvent('check_out');
  }

  Future<void> _recordEvent(String eventType) async {
  final user = supabase.auth.currentUser;
  if (user == null) return;

  setState(() => _isLoading = true);

  try {
    // Перевіряємо чи є організація для цього юзера
    final orgs = await supabase
        .from('organizations')
        .select()
        .limit(1);

    String orgId;

    if (orgs.isEmpty) {
      // Створюємо організацію
      final org = await supabase
          .from('organizations')
          .insert({'name': 'Моя організація'})
          .select()
          .single();
      orgId = org['id'];
    } else {
      orgId = orgs[0]['id'];
    }

    // Записуємо подію
    await supabase.from('attendance_records').insert({
      'employee_id': user.id,
      'org_id': orgId,
      'event_type': eventType,
      'method': 'manual',
      'timestamp': DateTime.now().toIso8601String(),
    });

    await _loadTodayRecords();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            eventType == 'check_in'
                ? '✓ Check-in зафіксовано'
                : '✓ Check-out зафіксовано',
          ),
          backgroundColor:
              eventType == 'check_in' ? Colors.green : Colors.orange,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  } catch (e) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Помилка: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  } finally {
    if (mounted) setState(() => _isLoading = false);
  }
}

  String _formatTime(DateTime? dt) {
    if (dt == null) return '--:--';
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final user = supabase.auth.currentUser;
    final checkIns = _todayRecords.where((r) => r['event_type'] == 'check_in').length;
    final checkOuts = _todayRecords.where((r) => r['event_type'] == 'check_out').length;
    final isCheckedIn = _lastEvent == 'check_in';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        backgroundColor: const Color(0xFF1A56DB),
        foregroundColor: Colors.white,
        actions: [
  IconButton(
    icon: const Icon(Icons.qr_code),
    onPressed: () {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => const QrScreen(),
        ),
      );
    },
  ),
  IconButton(
    icon: const Icon(Icons.refresh),
    onPressed: _loadTodayRecords,
  ),
  IconButton(
    icon: const Icon(Icons.logout),
    onPressed: () async {
      await supabase.auth.signOut();
      if (context.mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => const LoginScreen(),
          ),
        );
      }
    },
  ),
],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadTodayRecords,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Профіль
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE6F1FB),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: const Color(0xFF1A56DB),
                            radius: 24,
                            child: Text(
                              (user?.email ?? 'U')[0].toUpperCase(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 20,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user?.email ?? '',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  isCheckedIn ? 'На місці з ${_formatTime(_lastEventTime)}' : 'Не відмічений',
                                  style: TextStyle(
                                    color: isCheckedIn ? Colors.green : Colors.grey,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: isCheckedIn ? Colors.green : Colors.grey.shade300,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              isCheckedIn ? 'На місці' : 'Відсутній',
                              style: TextStyle(
                                color: isCheckedIn ? Colors.white : Colors.grey.shade700,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Кнопки Check-in / Check-out
                    const Text(
                      'Відмітитись',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: isCheckedIn ? null : _checkIn,
                            icon: const Icon(Icons.login),
                            label: const Text('Check-in'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1A56DB),
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: Colors.grey.shade300,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: isCheckedIn ? _checkOut : null,
                            icon: const Icon(Icons.logout),
                            label: const Text('Check-out'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0F6E56),
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: Colors.grey.shade300,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // Статистика
                    const Text(
                      'Сьогодні',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _StatCard(
                            label: 'Check-in',
                            value: '$checkIns',
                            color: Colors.blue,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _StatCard(
                            label: 'Check-out',
                            value: '$checkOuts',
                            color: Colors.orange,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _StatCard(
                            label: 'Записів',
                            value: '${_todayRecords.length}',
                            color: Colors.purple,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // Журнал сьогодні
                    const Text(
                      'Журнал сьогодні',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),

                    if (_todayRecords.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade200),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Center(
                          child: Text(
                            'Записів сьогодні ще немає',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ),
                      )
                    else
                      ...(_todayRecords.map((record) {
                        final isIn = record['event_type'] == 'check_in';
                        final time = DateTime.parse(record['timestamp']).toLocal();
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isIn
                                ? const Color(0xFFE6F1FB)
                                : const Color(0xFFE1F5EE),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                isIn ? Icons.login : Icons.logout,
                                color: isIn ? const Color(0xFF1A56DB) : const Color(0xFF0F6E56),
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Text(
                                isIn ? 'Check-in' : 'Check-out',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: isIn ? const Color(0xFF1A56DB) : const Color(0xFF0F6E56),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                _formatTime(time),
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        );
                      })),
                  ],
                ),
              ),
            ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
    );
  }
}