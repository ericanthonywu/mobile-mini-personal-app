import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:expense_tracker/core/theme/app_colors.dart';
import 'package:expense_tracker/core/theme/app_tokens.dart';
import 'package:expense_tracker/features/auth/providers/auth_provider.dart';
import 'package:expense_tracker/shared/widgets/app_logo.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  String _pin = '';
  static const int _pinLength = 6;
  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      duration: AppTokens.motionSlow,
      vsync: this,
    );
    _shakeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.elasticOut),
    );
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  void _appendDigit(String digit) {
    if (_pin.length >= _pinLength) return;
    HapticFeedback.lightImpact();
    setState(() => _pin += digit);
    if (_pin.length == _pinLength) {
      _submit();
    }
  }

  void _deleteDigit() {
    if (_pin.isEmpty) return;
    HapticFeedback.lightImpact();
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _submit() async {
    final notifier = ref.read(authProvider.notifier);
    await notifier.login(_pin);

    final state = ref.read(authProvider);
    if (state.error != null) {
      HapticFeedback.heavyImpact();
      if (mounted && !MediaQuery.disableAnimationsOf(context)) {
        _shakeController.forward(from: 0);
      }
      if (mounted) {
        setState(() => _pin = '');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            children: [
              const Spacer(flex: 2),
              _buildHeader(),
              const SizedBox(height: 36),
              _buildPinDots(authState),
              if (authState.error != null) ...[
                const SizedBox(height: AppTokens.spaceMd),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 16,
                      color: AppColors.error,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        authState.error!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.error,
                              fontWeight: FontWeight.w600,
                            ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ],
              const Spacer(),
              _buildNumpad(authState.isLoading),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return const AppLogo(
      size: 76,
      showTitle: true,
      subtitle: 'Enter PIN to continue',
      heroTag: 'app_logo_hero',
    );
  }

  Widget _buildPinDots(AuthState authState) {
    final dotDuration = AppTokens.durationOf(context, AppTokens.motionFast);

    return Semantics(
      label: 'PIN entry, ${_pin.length} of $_pinLength digits entered',
      child: AnimatedBuilder(
        animation: _shakeAnimation,
        builder: (context, child) {
          final offset = _shakeController.isAnimating
              ? 10 * (0.5 - _shakeAnimation.value).abs() * 2
              : 0.0;
          return Transform.translate(
            offset: Offset(offset, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_pinLength, (i) {
                final filled = i < _pin.length;
                final activeColor =
                    authState.error != null ? AppColors.error : AppColors.primary;
                return AnimatedContainer(
                  duration: dotDuration,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled ? activeColor : Colors.transparent,
                    border: Border.all(
                      color: filled ? activeColor : AppColors.borderStrong,
                      width: 1.5,
                    ),
                  ),
                );
              }),
            ),
          );
        },
      ),
    );
  }

  Widget _buildNumpad(bool isLoading) {
    if (isLoading) {
      return SizedBox(
        height: 292,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: AppColors.primaryLight),
              const SizedBox(height: AppTokens.spaceMd),
              Text(
                'Verifying PIN...',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      );
    }

    const keys = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['', '0', 'del'],
    ];

    return Column(
      children: keys.map((row) {
        return Padding(
          padding: const EdgeInsets.only(bottom: AppTokens.spaceMd),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: row.map((key) {
              if (key.isEmpty) return const SizedBox(width: 84, height: 64);
              return _NumpadKey(
                label: key,
                onTap: key == 'del' ? _deleteDigit : () => _appendDigit(key),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
  }
}

class _NumpadKey extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _NumpadKey({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDelete = label == 'del';

    return Semantics(
      button: true,
      label: isDelete ? 'Delete digit' : 'Digit $label',
      child: Material(
        color: AppColors.surfaceVariant,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          side: const BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashColor: AppColors.primaryLight.withValues(alpha: 0.16),
          highlightColor: AppColors.surfaceHighlight,
          child: SizedBox(
            width: 84,
            height: 64,
            child: Center(
              child: isDelete
                  ? const Icon(
                      Icons.backspace_outlined,
                      color: AppColors.textSecondary,
                      size: 22,
                    )
                  : Text(
                      label,
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontFeatures: AppTokens.tabularFigures,
                          ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
