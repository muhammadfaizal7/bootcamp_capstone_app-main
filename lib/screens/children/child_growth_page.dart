import 'package:capstone_app/models/analysis_history.dart';
import 'package:capstone_app/models/child_profile.dart';
import 'package:capstone_app/providers/input_child_data_provider.dart';
import 'package:capstone_app/screens/children/widgets/child_growth_chart.dart';
import 'package:capstone_app/screens/input_child_data/input_child_data_page.dart';
import 'package:capstone_app/services/auth_service.dart';
import 'package:capstone_app/services/firestore_service.dart';
import 'package:capstone_app/services/tf_lite_service.dart';
import 'package:capstone_app/utils/date_time_utils.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class ChildGrowthPage extends StatefulWidget {
  final ChildProfile childProfile;

  const ChildGrowthPage({super.key, required this.childProfile});

  @override
  State<ChildGrowthPage> createState() => _ChildGrowthPageState();
}

class _ChildGrowthPageState extends State<ChildGrowthPage> {
  late Future<List<AnalysisHistory>> _measurementsFuture;

  @override
  void initState() {
    super.initState();
    _measurementsFuture = _loadMeasurements();
  }

  Future<List<AnalysisHistory>> _loadMeasurements() {
    final userId = context.read<AuthService>().currentUser?.uid;
    if (userId == null) {
      return Future.error(
        StateError('Sesi pengguna tidak tersedia. Silakan masuk kembali.'),
      );
    }
    return context.read<FirestoreService>().getChildMeasurements(
      userId,
      widget.childProfile.id,
    );
  }

  Future<void> _refreshMeasurements() async {
    final future = _loadMeasurements();
    setState(() {
      _measurementsFuture = future;
    });
    try {
      await future;
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Pengukuran tidak dapat dimuat: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.childProfile.name)),
      body: FutureBuilder<List<AnalysisHistory>>(
        future: _measurementsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _buildError(snapshot.error.toString());
          }
          return _buildContent(snapshot.data ?? const []);
        },
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: FilledButton.icon(
          onPressed: _addMeasurement,
          icon: const Icon(Icons.add),
          label: const Text('Catat pengukuran'),
        ),
      ),
    );
  }

  Widget _buildContent(List<AnalysisHistory> measurements) {
    if (measurements.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.show_chart, size: 52),
              const SizedBox(height: 12),
              Text(
                'Belum ada pengukuran untuk ${widget.childProfile.name}.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'Catat pengukuran pertama melalui tombol di bawah. '
                'Pengukuran selanjutnya akan membentuk tren.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final latest = measurements.reduce(
      (a, b) => a.date.isAfter(b.date) ? a : b,
    );
    final chronologicalMeasurements = [...measurements]
      ..sort((a, b) => b.date.compareTo(a.date));
    return RefreshIndicator(
      onRefresh: _refreshMeasurements,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tren Z-Score TB/U',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${measurements.length} pengukuran · Terbaru: '
                    '${formatDateToString(latest.date)}',
                  ),
                  const SizedBox(height: 12),
                  ChildGrowthChart(measurements: measurements),
                  const Text(
                    'Sumbu mendatar menunjukkan usia (bulan); sumbu tegak '
                    'menunjukkan Z-Score. Garis putus-putus menandai '
                    'ambang -3, -2, +2, dan +3.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pengukuran terbaru',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${latest.nutritionalStatus.label} · '
                    'Z-Score ${latest.zScore.toStringAsFixed(2)}',
                    style: TextStyle(
                      color: latest.nutritionalStatus.color,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Riwayat pengukuran',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          for (final measurement in chronologicalMeasurements)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                '${measurement.ageInMonth} bulan · ${measurement.height} cm',
              ),
              subtitle: Text(formatDateToString(measurement.date)),
              trailing: Text(
                'Z ${measurement.zScore.toStringAsFixed(2)}',
                style: TextStyle(
                  color: measurement.nutritionalStatus.color,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const SizedBox(height: 8),
          const Text(
            'Grafik merupakan alat bantu pemantauan, bukan diagnosis medis. '
            'Bawa hasil pengukuran ke tenaga kesehatan untuk penilaian lebih lanjut.',
            style: TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildError(String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 44),
            const SizedBox(height: 12),
            const Text('Riwayat pengukuran belum dapat dimuat.'),
            const SizedBox(height: 8),
            Text(error, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () {
                setState(() {
                  _measurementsFuture = _loadMeasurements();
                });
              },
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addMeasurement() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (routeContext) => ChangeNotifierProvider(
          create: (_) => InputChildDataProvider(
            routeContext.read<TFLiteService>(),
            childProfile: widget.childProfile,
          ),
          child: const InputChildDataPage(),
        ),
      ),
    );
    if (mounted) {
      setState(() {
        _measurementsFuture = _loadMeasurements();
      });
    }
  }
}
