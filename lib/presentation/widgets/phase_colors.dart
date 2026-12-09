import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../providers/cycle_view.dart';

extension PhaseColors on CyclePhase {
  Color get color => switch (this) {
    CyclePhase.period || CyclePhase.predictedPeriod => AppTheme.flow,
    CyclePhase.fertile ||
    CyclePhase.ovulation ||
    CyclePhase.thermal => AppTheme.fertile,
    CyclePhase.luteal => AppTheme.lilacInk,
    CyclePhase.follicular => AppTheme.follicular,
    CyclePhase.unknown => AppTheme.muted,
  };

  Color get fill => switch (this) {
    CyclePhase.period || CyclePhase.predictedPeriod => AppTheme.flowSoft,
    CyclePhase.fertile ||
    CyclePhase.ovulation ||
    CyclePhase.thermal => AppTheme.fertileSoft,
    CyclePhase.luteal => AppTheme.lavender,
    CyclePhase.follicular => AppTheme.follicularSoft,
    CyclePhase.unknown => Colors.white,
  };

  Color get accent => switch (this) {
    CyclePhase.period || CyclePhase.predictedPeriod => AppTheme.flowAccent,
    CyclePhase.fertile ||
    CyclePhase.ovulation ||
    CyclePhase.thermal => AppTheme.fertileAccent,
    CyclePhase.luteal => AppTheme.lutealAccent,
    CyclePhase.follicular => AppTheme.follicularAccent,
    CyclePhase.unknown => AppTheme.muted,
  };
}
