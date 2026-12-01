import 'package:flutter/foundation.dart';

/// Registado pelo [MainNavigation]: troca aba visível no [IndexedStack] (índice do mesmo array `_pages`).
void Function(int tabIndex)? mainShellSwitchTab;

@visibleForTesting
void clearMainShellSwitchTabForTest() => mainShellSwitchTab = null;
