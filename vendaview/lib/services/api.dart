/// Endereços dos serviços do back-end.
///
/// Navegador no PC:    flutter run -d chrome
/// Celular na rede:    --dart-define=API_HOST=192.168.0.35
/// Outra rede (túnel): --dart-define=API_AUTH=https://... --dart-define=API_TRANSACOES=https://...
class Api {
  static const _host = String.fromEnvironment(
    'API_HOST',
    defaultValue: 'localhost',
  );

  static const auth = String.fromEnvironment(
    'API_AUTH',
    defaultValue: 'http://$_host:8001',
  );
  static const transacoes = String.fromEnvironment(
    'API_TRANSACOES',
    defaultValue: 'http://$_host:8002',
  );
  static const interacoes = String.fromEnvironment(
    'API_INTERACOES',
    defaultValue: 'http://$_host:8003',
  );

  static const limiteTempo = Duration(seconds: 10);
}
