import 'package:capstone_app/models/analysis_history.dart';
import 'package:capstone_app/screens/common/widgets/custom_button.dart';
import 'package:capstone_app/screens/common/widgets/custom_card.dart';
import 'package:capstone_app/screens/common/widgets/custom_divider.dart';
import 'package:capstone_app/screens/common/widgets/custom_snackbar.dart';
import 'package:capstone_app/screens/home/home_page.dart';
import 'package:capstone_app/utils/app_colors.dart';
import 'package:capstone_app/utils/app_text_styles.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/analysis_result_provider.dart';
import '../../utils/date_time_utils.dart';
import '../../utils/ui_state.dart';
import '../../widgets/name_avatar.dart';
import '../personalized_recommendation/personalized_recommendation_page.dart';

class AnalysisResultPage extends StatefulWidget {
  const AnalysisResultPage({super.key});

  @override
  State<AnalysisResultPage> createState() => _AnalysisResultPageState();
}

class _AnalysisResultPageState extends State<AnalysisResultPage> {
  @override
  Widget build(BuildContext context) {
    final resultState = context.watch<AnalysisResultProvider>().uiState;

    if (resultState is UiErrorState<bool>) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showErrorMessage(resultState.errorTitle, resultState.errorMessage);
      });
    } else if (resultState is UiSuccessState<bool>) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _backToHomePage();
      });
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Hasil Analisis')),
      body: SafeArea(
        top: false,
        bottom: true,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Consumer<AnalysisResultProvider>(
            builder: (context, provider, child) {
              final history = provider.analysisHistory;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Tanggal Analisis',
                        style: AppTextStyles.bodySmallText,
                      ),
                      Text(
                        formatDateToString(history.date),
                        style: AppTextStyles.bodySmallText,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildScreeningDisclaimer(),
                  const SizedBox(height: 16),
                  const DashedDivider(),
                  const SizedBox(height: 16),
                  const Text(
                    'Data Anak',
                    style: AppTextStyles.sectionTitleText,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      NameAvatar(name: history.name),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              history.name,
                              style: AppTextStyles.bodyHiEmText,
                            ),
                            Text(
                              history.gender,
                              style: AppTextStyles.captionLowEmText,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildRowFormattedInfo(
                    'Usia Anak',
                    '${history.ageInMonth} bulan',
                  ),
                  const SizedBox(height: 8),
                  _buildRowFormattedInfo(
                    'Tinggi Badan',
                    '${history.height} cm',
                  ),
                  // const SizedBox(height: 8),
                  // _buildRowFormattedInfo('Berat Badan', '${history.weight} kg'),
                  const SizedBox(height: 16),
                  const DashedDivider(),
                  const SizedBox(height: 16),
                  _buildStatusCard(history.nutritionalStatus),
                  const SizedBox(height: 12),
                  Text(
                    history.nutritionalStatus.summary,
                    style: AppTextStyles.bodySmallText,
                  ),
                  const SizedBox(height: 16),
                  const DashedDivider(),
                  const SizedBox(height: 16),
                  const Text(
                    'Detail Z-Score',
                    style: AppTextStyles.sectionTitleText,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Z-Score TB/U',
                    style: AppTextStyles.bodySmallLowEmText,
                  ),
                  const SizedBox(height: 8),
                  _buildZScoreCard(history.zScore),
                  const SizedBox(height: 16),
                  // const Text(
                  //   'Kategori TB/U',
                  //   style: AppTextStyles.bodySmallLowEmText,
                  // ),
                  // const SizedBox(height: 8),
                  // Text(history.zScoreCategory, style: AppTextStyles.bodyText),
                  // const SizedBox(height: 16),
                  _buildZScoreGuidance(),
                  const SizedBox(height: 16),
                  const DashedDivider(),
                  const SizedBox(height: 16),
                  const Text(
                    'Rekomendasi Selanjutnya',
                    style: AppTextStyles.sectionTitleText,
                  ),
                  const SizedBox(height: 8),
                  provider.recommendation == null
                      ? _buildGetRecommendation(provider)
                      : _buildShowRecommendation(provider),
                  history.isNewData || provider.isDataUpdated
                      ? Padding(
                          padding: const EdgeInsets.only(top: 24),
                          child: CustomDefaultButton(
                            label:
                                provider.isDataUpdated &&
                                    !provider.analysisHistory.isNewData
                                ? 'Simpan Ulang'
                                : 'Simpan Hasil Analisis',
                            isLoading: provider.uiState is UiLoadingState,
                            onClick: () async {
                              await provider.saveAnalysis();
                            },
                          ),
                        )
                      : const SizedBox(),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildRowFormattedInfo(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTextStyles.bodySmallText),
        Text(value, style: AppTextStyles.bodySmallText),
      ],
    );
  }

  Widget _buildStatusCard(NutritionalStatus nutritionalStatus) {
    return CustomDefaultCard(
      backgroundColor: nutritionalStatus.color,
      content: Row(
        children: [
          const Icon(Icons.face, size: 36, color: Colors.white),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Status TB/U',
                  style: AppTextStyles.captionText.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  nutritionalStatus.label,
                  style: AppTextStyles.bodyText.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScreeningDisclaimer() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF6FD),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.medical_information_outlined,
            color: AppColors.mainThemeColor,
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Hasil ini adalah skrining awal berdasarkan data yang dimasukkan, bukan diagnosis medis. Konsultasikan hasil dengan tenaga kesehatan untuk konfirmasi.',
              style: AppTextStyles.bodySmallText,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildZScoreCard(double zScore) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F9FC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            zScore.toStringAsFixed(2),
            style: AppTextStyles.titleText.copyWith(
              color: AppColors.mainThemeColor,
              fontSize: 28,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Nilai pembanding tinggi badan menurut umur',
            style: AppTextStyles.bodySmallLowEmText,
          ),
        ],
      ),
    );
  }

  Widget _buildZScoreGuidance() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(8)),
        border: Border.all(color: AppColors.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.info_outline_rounded, size: 12),
              const SizedBox(width: 8),
              Text(
                'Tentang Z-Score',
                style: AppTextStyles.bodySmallLowEmText.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Z-Score merupakan nilai pembanding antara data anak Anda dengan data sehat anak sebaya.',
            style: AppTextStyles.bodySmallLowEmText,
          ),
          const SizedBox(height: 8),
          const Text(
            '* Di atas 3 → Lebih tinggi dari rata-rata',
            style: AppTextStyles.bodySmallLowEmText,
          ),
          const SizedBox(height: 4),
          const Text(
            '* -2 sampai 3 → Sesuai rata-rata',
            style: AppTextStyles.bodySmallLowEmText,
          ),
          const SizedBox(height: 4),
          const Text(
            '* -3 sampai -2 → Pendek dibanding usia',
            style: AppTextStyles.bodySmallLowEmText,
          ),
          const SizedBox(height: 4),
          const Text(
            '* Di bawah -3 → Sangat pendek dibanding usia',
            style: AppTextStyles.bodySmallLowEmText,
          ),
        ],
      ),
    );
  }

  Widget _buildGetRecommendation(AnalysisResultProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Dapatkan rekomendasi yang dipersonalisasi sesuai dengan hasil analisis dan usia anak Anda.',
          style: AppTextStyles.bodySmallText,
        ),
        const SizedBox(height: 4),
        const Text(
          '* Fitur ini membutuhkan koneksi internet',
          style: AppTextStyles.captionLowEmText,
        ),
        const SizedBox(height: 8),
        CustomCompactOutlinedButton(
          label: 'Dapatkan Rekomendasi',
          textStyle: AppTextStyles.bodySmallText,
          onClick: () async {
            var dialogVisible = true;
            _showProgressDialog(
              onCancel: () {
                dialogVisible = false;
                provider.cancelRecommendation();
              },
            );
            final result = await provider.getRecommendation();
            if (mounted) {
              if (dialogVisible) Navigator.pop(context);

              if (result) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => PersonalizedRecommendationPage(
                      recommendationContent: provider.recommendation ?? '',
                      analysisHistory: provider.analysisHistory,
                    ),
                  ),
                );
              } else if (!provider.recommendationCancelled) {
                _showRecommendationError(
                  provider.recommendationErrorMessage ??
                      'Terjadi kesalahan yang tidak diketahui. Silakan coba lagi.',
                );
              }
            }
          },
        ),
      ],
    );
  }

  Widget _buildShowRecommendation(AnalysisResultProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Rekomendasi yang dipersonalisasi sesuai dengan hasil analisis dan usia anak Anda sudah berhasil didapatkan. Silahkan klik tombol di bawah untuk melihat',
          style: AppTextStyles.bodySmallText,
        ),
        const SizedBox(height: 8),
        CustomCompactOutlinedButton(
          label: 'Lihat Rekomendasi',
          textStyle: AppTextStyles.bodySmallText,
          onClick: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => PersonalizedRecommendationPage(
                  recommendationContent: provider.recommendation ?? '',
                  analysisHistory: provider.analysisHistory,
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  void _showErrorMessage(String title, String message) {
    showSnackBar(context, title, message);
    context.read<AnalysisResultProvider>().resetState();
  }

  void _showRecommendationError(String message) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Gagal mengambil rekomendasi'),
        content: SingleChildScrollView(child: Text(message)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  void _backToHomePage() {
    final provider = context.read<AnalysisResultProvider>();
    showSnackBar(
      context,
      provider.lastSaveWasSynced == true
          ? 'Hasil analisis tersimpan'
          : 'Hasil tersimpan di perangkat',
      provider.lastSaveWasSynced == true
          ? 'Data berhasil disinkronkan.'
          : 'Data akan disinkronkan saat internet tersedia.',
    );
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const HomePage()),
      (Route<dynamic> route) => false,
    );
  }

  void _showProgressDialog({required VoidCallback onCancel}) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return PopScope(
          canPop: false,
          child: AlertDialog(
            content: const Row(
              children: [
                CircularProgressIndicator(),
                SizedBox(width: 16),
                Expanded(child: Text('Mengambil rekomendasi...')),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  onCancel();
                  Navigator.pop(dialogContext);
                },
                child: const Text('Batalkan'),
              ),
            ],
          ),
        );
      },
      barrierDismissible: false,
    );
  }
}
