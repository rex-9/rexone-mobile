/// Request keys for client log payloads sent to RexOne Core.
class LogKeys {
  const LogKeys._();

  static const message = 'message';
  static const severity = 'severity';
  static const platform = 'platform';
  static const environment = 'environment';
  static const appVersion = 'app_version';
  static const os = 'os';
  static const osVersion = 'os_version';
  static const device = 'device';
  static const url = 'url';
  static const method = 'method';
  static const stackTrace = 'stack_trace';
  static const localStorageKeys = 'local_storage_keys';
  static const metadata = 'metadata';
  static const log = 'log';

  // Canonical Client::Log::Metadata keys (Law U15)
  static const component = 'component';
  static const action = 'action';
  static const endpoint = 'endpoint';
  static const attempt = 'attempt';
  static const userId = 'user_id';
  static const statusCode = 'status_code';
  static const errorType = 'error_type';
}
