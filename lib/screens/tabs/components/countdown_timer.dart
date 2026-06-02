import 'package:flutter/material.dart';

class CountdownTimer extends StatefulWidget {
  final int duration; // in seconds
  final VoidCallback onCountdownEnd;
  final VoidCallback onCancel;
  final bool isActive;

  const CountdownTimer({
    super.key,
    required this.duration,
    required this.onCountdownEnd,
    required this.onCancel,
    this.isActive = false,
  });

  @override
  State<CountdownTimer> createState() => _CountdownTimerState();
}

class _CountdownTimerState extends State<CountdownTimer>
    with TickerProviderStateMixin {
  late int _remainingSeconds;
  late AnimationController _scaleController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _remainingSeconds = widget.duration;
    _setupAnimation();
    if (widget.isActive) {
      _startCountdown();
    }
  }

  void _setupAnimation() {
    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.easeInOut),
    );
  }

  @override
  void didUpdateWidget(covariant CountdownTimer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _remainingSeconds = widget.duration;
      _startCountdown();
    }
  }

  void _startCountdown() {
    Future.doWhile(() async {
      if (!widget.isActive || _remainingSeconds <= 0) {
        if (_remainingSeconds == 0) {
          widget.onCountdownEnd();
        }
        return false;
      }

      await Future.delayed(const Duration(seconds: 1));

      if (mounted) {
        setState(() {
          _remainingSeconds--;
        });

        if (_remainingSeconds == 0) {
          widget.onCountdownEnd();
          return false;
        }
      }
      return true;
    });
  }

  @override
  void dispose() {
    _scaleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isActive) {
      return const SizedBox.shrink();
    }

    final progress = _remainingSeconds / widget.duration;
    final backgroundColor = Colors.redAccent.withOpacity(0.1);
    final borderColor = Colors.redAccent.withOpacity(0.5);

    return ScaleTransition(
      scale: _scaleAnimation,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: backgroundColor,
          border: Border.all(color: borderColor, width: 2),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.redAccent.withOpacity(0.2),
              blurRadius: 20,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          children: [
            // Circular countdown progress
            Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 160,
                  height: 160,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 8,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Color.lerp(
                        Colors.redAccent,
                        Colors.orange,
                        1 - progress,
                      )!,
                    ),
                    backgroundColor: Colors.white.withOpacity(0.1),
                  ),
                ),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _remainingSeconds.toString(),
                      style: const TextStyle(
                        color: Colors.redAccent,
                        fontSize: 64,
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                    Text(
                      _remainingSeconds == 1 ? 'second' : 'seconds',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.6),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 24),
            // Message
            const Text(
              'Alert will be sent to your trusted contacts',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            // Cancel button
            GestureDetector(
              onTap: widget.onCancel,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: Colors.white.withOpacity(0.3),
                    width: 1.5,
                  ),
                  borderRadius: BorderRadius.circular(8),
                  color: Colors.white.withOpacity(0.05),
                ),
                child: const Text(
                  'Cancel',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
