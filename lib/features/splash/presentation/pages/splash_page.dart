import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/widgets/state_views.dart';
import '../cubit/app_start_cubit.dart';

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: SafeArea(
        child: Center(
          child: BlocBuilder<AppStartCubit, AppStartState>(
            builder: (context, state) {
              if (state.status == AppStartStatus.failure) {
                return Card(
                  margin: const EdgeInsets.all(AppSpacing.xl),
                  child: ErrorView(
                    message: state.error?.userMessage ?? 'Could not start the app.',
                    onRetry: context.read<AppStartCubit>().start,
                  ),
                );
              }
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: const Icon(Icons.local_taxi_rounded,
                        size: 46, color: AppColors.primary),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'Hail',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  const SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
