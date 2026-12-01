import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class PreferencesService {
  SharedPreferences? _preferences;

  Future<void> init() async {
    _preferences = await SharedPreferences.getInstance();
  }

  Future<bool> getIsLoggedIn() async {
    if (_preferences == null) {
      await init();
    }
    return _preferences?.getBool('isLoggedIn') ?? false;
  }

  Future<void> setLoggedIn(bool value) async {
    if (_preferences == null) {
      await init();
    }
    await _preferences?.setBool('isLoggedIn', value);
  }

  Future<String?> getUserData() async {
    if (_preferences == null) {
      await init();
    }
    return _preferences?.getString('userData');
  }

  Future<void> setUserData(String userData) async {
    if (_preferences == null) {
      await init();
    }
    await _preferences?.setString('userData', userData);
  }

  Future<void> clearUserData() async {
    if (_preferences == null) {
      await init();
    }
    await _preferences?.remove('userData');
    await _preferences?.remove('isLoggedIn');
  }

  Future<bool> getHasSeenOnboarding() async {
    if (_preferences == null) {
      await init();
    }
    return _preferences?.getBool('hasSeenOnboarding') ?? false;
  }

  Future<void> setHasSeenOnboarding(bool value) async {
    if (_preferences == null) {
      await init();
    }
    await _preferences?.setBool('hasSeenOnboarding', value);
  }

  /// Obtém os dados completos do usuário como Map
  Future<Map<String, dynamic>?> getUserDataMap() async {
    final userDataString = await getUserData();
    if (userDataString == null) {
      return null;
    }
    try {
      return json.decode(userDataString) as Map<String, dynamic>;
    } catch (e) {
      return null;
    }
  }

  /// Obtém apenas os dados do usuário (sem token e outras informações de sessão)
  Future<Map<String, dynamic>?> getUserInfo() async {
    final userData = await getUserDataMap();
    if (userData == null) {
      return null;
    }
    return userData['usuario'] as Map<String, dynamic>?;
  }

  /// Obtém um campo específico dos dados do usuário
  Future<dynamic> getUserField(String field) async {
    final userInfo = await getUserInfo();
    if (userInfo == null) {
      return null;
    }
    return userInfo[field];
  }

  /// Obtém o objetivo de pontos baseado no nível do usuário
  /// Fórmula: objetivo = nível * 2500 (ex: nível 2 = 5000 pontos)
  Future<int> getPointsObjective() async {
    if (_preferences == null) {
      await init();
    }
    
    // Tenta obter objetivo salvo, se não existir calcula baseado no nível
    final savedObjective = _preferences?.getInt('points_objective');
    if (savedObjective != null) {
      return savedObjective;
    }
    
    // Calcula objetivo baseado no nível
    final userInfo = await getUserInfo();
    if (userInfo != null) {
      final nivel = userInfo['nivel'] ?? 1;
      final objective = nivel * 2500;
      // Salva para referência futura
      await _preferences?.setInt('points_objective', objective);
      return objective;
    }
    
    // Valor padrão se não houver dados
    return 2500;
  }

  /// Define o objetivo de pontos manualmente
  Future<void> setPointsObjective(int objective) async {
    if (_preferences == null) {
      await init();
    }
    await _preferences?.setInt('points_objective', objective);
  }

  /// Obtém os pontos acumulados do usuário
  Future<int> getAccumulatedPoints() async {
    final userInfo = await getUserInfo();
    if (userInfo != null) {
      return userInfo['pontuacao'] ?? 0;
    }
    return 0;
  }

  /// Calcula os pontos restantes para alcançar o objetivo
  Future<int> getRemainingPoints() async {
    final objective = await getPointsObjective();
    final accumulated = await getAccumulatedPoints();
    final remaining = objective - accumulated;
    return remaining > 0 ? remaining : 0;
  }

  /// Calcula o progresso em porcentagem (0.0 a 1.0)
  Future<double> getPointsProgress() async {
    final objective = await getPointsObjective();
    if (objective <= 0) {
      return 0.0;
    }
    final accumulated = await getAccumulatedPoints();
    final progress = accumulated / objective;
    // Limita entre 0.0 e 1.0
    return progress > 1.0 ? 1.0 : (progress < 0.0 ? 0.0 : progress);
  }

  /// Obtém todas as informações de progresso de pontos
  Future<Map<String, dynamic>> getPointsProgressInfo() async {
    final objective = await getPointsObjective();
    final accumulated = await getAccumulatedPoints();
    final remaining = await getRemainingPoints();
    final progress = await getPointsProgress();
    
    return {
      'objective': objective,
      'accumulated': accumulated,
      'remaining': remaining,
      'progress': progress,
      'progressPercentage': (progress * 100).round(),
    };
  }
}
