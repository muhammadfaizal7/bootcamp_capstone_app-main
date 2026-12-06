import 'package:capstone_app/models/child_profile.dart';
import 'package:capstone_app/screens/children/child_growth_page.dart';
import 'package:capstone_app/services/auth_service.dart';
import 'package:capstone_app/services/firestore_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class ChildProfilesPage extends StatefulWidget {
  const ChildProfilesPage({super.key});

  @override
  State<ChildProfilesPage> createState() => _ChildProfilesPageState();
}

class _ChildProfilesPageState extends State<ChildProfilesPage> {
  late Future<List<ChildProfile>> _profilesFuture;

  @override
  void initState() {
    super.initState();
    _profilesFuture = _loadProfiles();
  }

  Future<List<ChildProfile>> _loadProfiles() {
    final userId = context.read<AuthService>().currentUser?.uid;
    if (userId == null) {
      return Future.error(
        StateError('Sesi pengguna tidak tersedia. Silakan masuk kembali.'),
      );
    }
    return context.read<FirestoreService>().getChildProfiles(userId);
  }

  Future<void> _refreshProfiles() async {
    final future = _loadProfiles();
    setState(() {
      _profilesFuture = future;
    });
    try {
      await future;
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Profil tidak dapat dimuat: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profil Anak')),
      body: FutureBuilder<List<ChildProfile>>(
        future: _profilesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _buildError(snapshot.error.toString());
          }

          final profiles = snapshot.data ?? const <ChildProfile>[];
          if (profiles.isEmpty) return _buildEmptyState();

          return RefreshIndicator(
            onRefresh: _refreshProfiles,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Pilih profil untuk melihat riwayat pengukuran dan tren '
                  'TB/U anak.',
                ),
                const SizedBox(height: 12),
                for (final profile in profiles) ...[
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        child: Text(_initials(profile.name)),
                      ),
                      title: Text(profile.name),
                      subtitle: Text(
                        '${profile.gender}'
                        '${profile.isSynced ? '' : ' • Menunggu sinkronisasi'}',
                      ),
                      trailing: Icon(
                        profile.isSynced
                            ? Icons.chevron_right
                            : Icons.cloud_off_outlined,
                      ),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                ChildGrowthPage(childProfile: profile),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createProfile,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Tambah anak'),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.child_care, size: 56),
            const SizedBox(height: 12),
            Text(
              'Belum ada profil anak',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            const Text(
              'Buat profil agar beberapa pengukuran dapat dicatat pada anak '
              'yang sama dan ditampilkan sebagai tren.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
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
            const Icon(Icons.cloud_off_outlined, size: 44),
            const SizedBox(height: 12),
            const Text(
              'Profil belum dapat dimuat',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(error, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () {
                setState(() {
                  _profilesFuture = _loadProfiles();
                });
              },
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _createProfile() async {
    final nameController = TextEditingController();
    String? selectedGender;
    final draft = await showDialog<({String name, String gender})>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Tambah profil anak'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setDialogState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Nama anak',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: selectedGender,
                decoration: const InputDecoration(
                  labelText: 'Jenis kelamin',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'Laki - Laki',
                    child: Text('Laki-laki'),
                  ),
                  DropdownMenuItem(
                    value: 'Perempuan',
                    child: Text('Perempuan'),
                  ),
                ],
                onChanged: (value) {
                  setDialogState(() => selectedGender = value);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed:
                  nameController.text.trim().isEmpty || selectedGender == null
                  ? null
                  : () {
                      final name = nameController.text.trim();
                      Navigator.pop(dialogContext, (
                        name: name,
                        gender: selectedGender!,
                      ));
                    },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    nameController.dispose();
    if (draft == null || !mounted) return;

    final userId = context.read<AuthService>().currentUser?.uid;
    if (userId == null) return;

    try {
      final profile = await context.read<FirestoreService>().createChildProfile(
        userId: userId,
        name: draft.name,
        gender: draft.gender,
      );
      if (!mounted) return;
      setState(() {
        _profilesFuture = _loadProfiles();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            profile.isSynced
                ? 'Profil anak berhasil disimpan.'
                : 'Profil tersimpan di perangkat dan menunggu sinkronisasi.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Profil tidak dapat disimpan: $error')),
      );
    }
  }

  String _initials(String name) {
    final words = name.trim().split(RegExp(r'\s+'));
    return words.take(2).map((word) => word[0].toUpperCase()).join();
  }
}
