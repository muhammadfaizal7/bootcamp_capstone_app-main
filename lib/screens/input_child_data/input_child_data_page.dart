import 'package:capstone_app/providers/analysis_result_provider.dart';
import 'package:capstone_app/screens/common/widgets/custom_button.dart';
import 'package:capstone_app/screens/common/widgets/custom_text_field.dart';
import 'package:capstone_app/screens/input_child_data/widgets/gender_chip.dart';
import 'package:capstone_app/services/firestore_service.dart';
import 'package:capstone_app/utils/app_text_styles.dart';
import 'package:capstone_app/utils/ui_state.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/analysis_history.dart';
import '../../providers/input_child_data_provider.dart';
import '../../services/auth_service.dart';
import '../analysis_result/analysis_result_page.dart';

class InputChildDataPage extends StatefulWidget {
  const InputChildDataPage({super.key});

  @override
  State<InputChildDataPage> createState() => _InputChildDataPageState();
}

class _InputChildDataPageState extends State<InputChildDataPage> {
  final _nameController = TextEditingController();
  final _ageController = TextEditingController();

  // final _weightController = TextEditingController();
  final _heightController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    // _weightController.dispose();
    _heightController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final resultState = context.watch<InputChildDataProvider>().uiState;
    final childProfile = context.read<InputChildDataProvider>().childProfile;
    if (childProfile != null && _nameController.text.isEmpty) {
      _nameController.text = childProfile.name;
    }

    if (resultState is UiErrorState<AnalysisHistory>) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showErrorMessage(resultState.errorMessage);
      });
    } else if (resultState is UiSuccessState<AnalysisHistory>) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _toResultPage(resultState.data);
      });
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Input Data Pengukuran')),
      body: Consumer<InputChildDataProvider>(
        builder: (context, provider, child) {
          return SafeArea(
            top: false,
            bottom: true,
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Masukkan data anak balita Anda sesuai form di bawah untuk melakukan analisis.',
                          style: AppTextStyles.bodyText,
                        ),
                        const SizedBox(height: 12),
                        _buildScreeningNotice(),
                        const SizedBox(height: 24),
                        const Text('Nama Anak', style: AppTextStyles.labelText),
                        const SizedBox(height: 8),
                        CustomDefaultTextField(
                          controller: _nameController,
                          hint: childProfile == null
                              ? 'Masukkan Nama Anak'
                              : 'Nama profil anak',
                          readOnly: childProfile != null,
                          onChanged: (value) {
                            provider.changeFormCompletionStatus(
                              _checkAllFieldsFilled(provider),
                            );
                          },
                        ),
                        if (childProfile != null) ...[
                          const SizedBox(height: 4),
                          const Text(
                            'Pengukuran ini akan ditambahkan ke profil anak.',
                            style: AppTextStyles.captionLowEmText,
                          ),
                        ],
                        const SizedBox(height: 16),
                        _buildGenderRadio(provider),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              flex: 1,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Usia Anak',
                                    style: AppTextStyles.labelText,
                                  ),
                                  const SizedBox(height: 8),
                                  CustomDefaultTextField(
                                    controller: _ageController,
                                    hint: 'Contoh: 24',
                                    keyboardType: TextInputType.number,
                                    isDigitOnly: true,
                                    suffix: const Text(
                                      'bulan',
                                      style: AppTextStyles.bodyLowEmText,
                                    ),
                                    onChanged: (value) {
                                      var age = int.tryParse(value);
                                      provider.changeIsAgeInputValid(
                                        value.isNotEmpty &&
                                            (age == null || age > 60),
                                      );
                                      provider.changeFormCompletionStatus(
                                        _checkAllFieldsFilled(provider),
                                      );
                                    },
                                  ),
                                  provider.isAgeInputValid
                                      ? Padding(
                                          padding:
                                              const EdgeInsetsGeometry.only(
                                                top: 8,
                                              ),
                                          child: Text(
                                            'Masukkan usia bulat antara 0–60 bulan',
                                            style: AppTextStyles.captionText
                                                .copyWith(
                                                  color: Colors.redAccent,
                                                ),
                                          ),
                                        )
                                      : const Padding(
                                          padding: EdgeInsets.only(top: 8),
                                          child: Text(
                                            'Usia anak dalam bulan (maksimal 60)',
                                            style:
                                                AppTextStyles.captionLowEmText,
                                          ),
                                        ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(flex: 1, child: SizedBox()),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              flex: 1,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Tinggi Badan',
                                    style: AppTextStyles.labelText,
                                  ),
                                  const SizedBox(height: 8),
                                  CustomDefaultTextField(
                                    controller: _heightController,
                                    hint: 'Contoh: 82,5',
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    allowDecimal: true,
                                    suffix: const Text(
                                      'cm',
                                      style: AppTextStyles.bodyLowEmText,
                                    ),
                                    onChanged: (value) {
                                      provider.changeFormCompletionStatus(
                                        _checkAllFieldsFilled(provider),
                                      );
                                    },
                                  ),
                                  _isHeightInputInvalid
                                      ? Padding(
                                          padding: const EdgeInsets.only(
                                            top: 8,
                                          ),
                                          child: Text(
                                            'Tinggi badan harus lebih dari 0 cm',
                                            style: AppTextStyles.captionText
                                                .copyWith(
                                                  color: Colors.redAccent,
                                                ),
                                          ),
                                        )
                                      : const Padding(
                                          padding: EdgeInsets.only(top: 8),
                                          child: Text(
                                            'Gunakan tinggi badan dalam cm',
                                            style:
                                                AppTextStyles.captionLowEmText,
                                          ),
                                        ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(flex: 1, child: SizedBox()),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _build3TRadio(provider),
                      ],
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(16),
                  child: CustomDefaultButton(
                    label: 'Analisis',
                    isEnabled: provider.isFormCompleted,
                    isLoading: provider.uiState is UiLoadingState,
                    onClick: () async {
                      await provider.startAnalyze(
                        _nameController.text,
                        _ageController.text,
                        _heightController.text,
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildGenderRadio(InputChildDataProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Jenis Kelamin', style: AppTextStyles.labelText),
        const SizedBox(height: 8),
        Row(
          children: [
            GenderChip(
              label: 'Laki - Laki',
              isSelected: provider.selectedGender == 0,
              onClick: () {
                provider.changeSelectedGender(0);
                provider.changeFormCompletionStatus(
                  _checkAllFieldsFilled(provider),
                );
              },
            ),
            const SizedBox(width: 12),
            GenderChip(
              label: 'Perempuan',
              isSelected: provider.selectedGender == 1,
              onClick: () {
                provider.changeSelectedGender(1);
                provider.changeFormCompletionStatus(
                  _checkAllFieldsFilled(provider),
                );
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _build3TRadio(InputChildDataProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Apakah Anda tinggal di daerah 3T?',
          style: AppTextStyles.labelText,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            GenderChip(
              label: 'Ya',
              isSelected: provider.is3t == true,
              onClick: () {
                provider.changeIs3t(true);
                provider.changeFormCompletionStatus(
                  _checkAllFieldsFilled(provider),
                );
              },
            ),
            const SizedBox(width: 12),
            GenderChip(
              label: 'Tidak',
              isSelected: provider.is3t == false,
              onClick: () {
                provider.changeIs3t(false);
                provider.changeFormCompletionStatus(
                  _checkAllFieldsFilled(provider),
                );
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildScreeningNotice() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF6FD),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 20, color: Color(0xFF1678B5)),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Siapkan hasil pengukuran terbaru. Analisis ini merupakan skrining awal, bukan diagnosis medis.',
              style: AppTextStyles.bodySmallText,
            ),
          ),
        ],
      ),
    );
  }

  bool get _isHeightInputInvalid {
    final value = _heightController.text.trim();
    if (value.isEmpty) return false;

    final height = _parseHeight(value);
    return height == null || !height.isFinite || height <= 0;
  }

  bool _checkAllFieldsFilled(InputChildDataProvider provider) {
    final age = int.tryParse(_ageController.text);
    final height = _parseHeight(_heightController.text);

    return _nameController.text.trim().isNotEmpty &&
        age != null &&
        age >= 0 &&
        age <= 60 &&
        height != null &&
        height.isFinite &&
        height > 0 &&
        provider.selectedGender != null &&
        provider.is3t != null;
  }

  double? _parseHeight(String value) {
    return double.tryParse(value.trim().replaceAll(',', '.'));
  }

  void _showErrorMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 1)),
    );
    context.read<InputChildDataProvider>().resetState();
  }

  void _toResultPage(AnalysisHistory data) {
    context.read<InputChildDataProvider>().resetState();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) {
          return ChangeNotifierProvider(
            create: (context) => AnalysisResultProvider(
              data,
              context.read<FirestoreService>(),
              context.read<AuthService>(),
            ),
            child: const AnalysisResultPage(),
          );
        },
      ),
    );
  }
}
